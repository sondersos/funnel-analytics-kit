from __future__ import annotations

import csv
import hashlib
import re
from datetime import datetime
from pathlib import Path
from typing import Dict, Iterable, List, Mapping

import pytest
import yaml

from generator.generate_synthetic_data import CSV_FIELDS, generate_dataset


REPO_ROOT = Path(__file__).resolve().parents[1]
CALIBRATION = REPO_ROOT / "generator" / "calibration.yml"
HASH_PATTERN = re.compile(r"^[0-9a-f]{20}$")


def _rows(path: Path) -> List[Dict[str, str]]:
    with path.open("r", encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def _digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _conditional_rate(rows: Iterable[Mapping[str, str]], denominator: str, numerator: str) -> float:
    eligible = [row for row in rows if row[denominator]]
    return sum(1 for row in eligible if row[numerator]) / len(eligible)


def _assert_chronological(row: Mapping[str, str], columns: Iterable[str]) -> None:
    observed = [datetime.fromisoformat(row[column]) for column in columns if row[column]]
    assert observed == sorted(observed)


@pytest.fixture()
def generated(tmp_path: Path) -> Path:
    output = tmp_path / "raw"
    generate_dataset(CALIBRATION, output)
    return output


def test_generator_is_byte_deterministic(tmp_path: Path) -> None:
    first = tmp_path / "first"
    second = tmp_path / "second"
    first_counts = generate_dataset(CALIBRATION, first)
    second_counts = generate_dataset(CALIBRATION, second)

    assert first_counts == second_counts
    for filename in CSV_FIELDS:
        assert _digest(first / filename) == _digest(second / filename)


def test_generator_writes_exact_source_contracts(generated: Path) -> None:
    assert {path.name for path in generated.glob("*.csv")} == set(CSV_FIELDS)
    for filename, expected_header in CSV_FIELDS.items():
        with (generated / filename).open("r", encoding="utf-8", newline="") as handle:
            header = next(csv.reader(handle))
        assert header == list(expected_header)


def test_generated_identifiers_are_pseudonymous_and_no_pii_fields_exist(generated: Path) -> None:
    forbidden_header_fragments = {"name", "email", "company", "phone", "client"}
    all_hashes = []
    for filename, fields in CSV_FIELDS.items():
        assert not forbidden_header_fragments.intersection(fields)
        rows = _rows(generated / filename)
        all_hashes.extend(row["contact_hash"] for row in rows)
        assert all("@" not in value for row in rows for value in row.values())

    assert all(HASH_PATTERN.fullmatch(value) for value in all_hashes)


def test_raw_journeys_are_chronological(generated: Path) -> None:
    for row in _rows(generated / "content_performance.csv"):
        _assert_chronological(row, ("impression_at", "profile_view_at", "engagement_at"))
    for row in _rows(generated / "outreach_activity.csv"):
        _assert_chronological(
            row,
            (
                "outreach_sent_at",
                "profile_view_at",
                "engagement_at",
                "conversation_started_at",
                "qualified_at",
                "proposal_sent_at",
            ),
        )
    for row in _rows(generated / "marketplace_proposals.csv"):
        _assert_chronological(row, ("proposal_sent_at", "replied_at", "interview_at", "hired_at"))
    for row in _rows(generated / "calls.csv"):
        _assert_chronological(row, ("booked_at", "held_at"))


def test_observed_conditional_rates_track_documented_calibration(generated: Path) -> None:
    with CALIBRATION.open("r", encoding="utf-8") as handle:
        config = yaml.safe_load(handle)

    content = _rows(generated / "content_performance.csv")
    content_p = config["channels"]["organic_content"]["probabilities"]
    assert _conditional_rate(content, "impression_at", "profile_view_at") == pytest.approx(
        content_p["profile_view"], abs=0.025
    )
    assert _conditional_rate(content, "profile_view_at", "engagement_at") == pytest.approx(
        content_p["engagement"], abs=0.035
    )

    outreach = _rows(generated / "outreach_activity.csv")
    direct = [row for row in outreach if row["channel"] == "direct_message"]
    direct_p = config["channels"]["direct_message"]["probabilities"]
    transitions = (
        ("outreach_sent_at", "profile_view_at", "profile_view"),
        ("profile_view_at", "engagement_at", "engagement"),
        ("engagement_at", "conversation_started_at", "conversation_started"),
        ("conversation_started_at", "qualified_at", "qualified_lead"),
    )
    for denominator, numerator, config_key in transitions:
        assert _conditional_rate(direct, denominator, numerator) == pytest.approx(
            direct_p[config_key], abs=0.04
        )

    proposals = _rows(generated / "marketplace_proposals.csv")
    marketplace_p = config["channels"]["services_marketplace"]["probabilities"]
    assert _conditional_rate(proposals, "proposal_sent_at", "replied_at") == pytest.approx(
        marketplace_p["reply"], abs=0.04
    )
    assert _conditional_rate(proposals, "replied_at", "interview_at") == pytest.approx(
        marketplace_p["interview"], abs=0.07
    )


def test_revenue_values_are_synthetic_rounded_and_in_range(generated: Path) -> None:
    with CALIBRATION.open("r", encoding="utf-8") as handle:
        revenue_config = yaml.safe_load(handle)["revenue"]
    amounts = [float(row["amount_usd"]) for row in _rows(generated / "revenue.csv")]

    assert amounts
    assert min(amounts) >= revenue_config["minimum_usd"]
    assert max(amounts) <= revenue_config["maximum_usd"]
    assert all(
        (amount - revenue_config["minimum_usd"]) % revenue_config["increment_usd"] == 0
        for amount in amounts
    )


def test_every_synthetic_win_has_one_revenue_row(generated: Path) -> None:
    revenue = _rows(generated / "revenue.csv")
    revenue_contacts = [row["contact_hash"] for row in revenue]
    marketplace_wins = [
        row["contact_hash"]
        for row in _rows(generated / "marketplace_proposals.csv")
        if row["hired_at"]
    ]

    assert len(revenue_contacts) == len(set(revenue_contacts))
    assert set(marketplace_wins).issubset(revenue_contacts)
    assert all(
        row["channel"] == "services_marketplace"
        for row in revenue
        if row["contact_hash"] in marketplace_wins
    )


def test_seed_override_changes_output(tmp_path: Path) -> None:
    first = tmp_path / "first"
    second = tmp_path / "second"
    generate_dataset(CALIBRATION, first, seed_override=101)
    generate_dataset(CALIBRATION, second, seed_override=202)
    assert _digest(first / "content_performance.csv") != _digest(
        second / "content_performance.csv"
    )


def test_checked_in_raw_data_matches_generator(tmp_path: Path) -> None:
    regenerated = tmp_path / "regenerated"
    generate_dataset(CALIBRATION, regenerated)
    checked_in = REPO_ROOT / "data" / "raw"
    for filename in CSV_FIELDS:
        assert _digest(checked_in / filename) == _digest(regenerated / filename)
