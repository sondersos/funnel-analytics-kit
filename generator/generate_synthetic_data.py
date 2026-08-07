#!/usr/bin/env python3
"""Generate deterministic, calibrated, synthetic funnel source CSVs.

The generator intentionally uses no names, email addresses, organizations, or
external datasets. Every contact identifier is a stable hash of a synthetic
namespace, channel, and sequence number.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import os
import random
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Dict, Iterable, List, Mapping, Optional, Sequence

import yaml


REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CONFIG = Path(__file__).with_name("calibration.yml")
DEFAULT_OUTPUT = REPO_ROOT / "data" / "raw"

CSV_FIELDS: Mapping[str, Sequence[str]] = {
    "content_performance.csv": (
        "touch_id",
        "contact_hash",
        "channel",
        "content_asset",
        "impression_at",
        "profile_view_at",
        "engagement_at",
        "hours_spent",
    ),
    "outreach_activity.csv": (
        "activity_id",
        "contact_hash",
        "channel",
        "outreach_sent_at",
        "profile_view_at",
        "engagement_at",
        "conversation_started_at",
        "qualified_at",
        "proposal_sent_at",
        "hours_spent",
        "outcome",
    ),
    "marketplace_proposals.csv": (
        "proposal_id",
        "contact_hash",
        "channel",
        "proposal_sent_at",
        "replied_at",
        "interview_at",
        "hired_at",
        "hours_spent",
        "outcome",
    ),
    "calls.csv": (
        "call_id",
        "contact_hash",
        "channel",
        "booked_at",
        "held_at",
        "duration_minutes",
        "hours_spent",
        "outcome",
    ),
    "revenue.csv": (
        "revenue_id",
        "contact_hash",
        "channel",
        "signed_at",
        "amount_usd",
        "status",
    ),
}


def load_calibration(path: Path) -> Dict[str, Any]:
    """Load and minimally validate the human-readable calibration contract."""
    with path.open("r", encoding="utf-8") as handle:
        config = yaml.safe_load(handle)
    if not isinstance(config, dict) or not isinstance(config.get("channels"), dict):
        raise ValueError("calibration.yml must define a channels mapping")
    for channel_name, channel in config["channels"].items():
        probabilities = channel.get("probabilities", {})
        for stage, value in probabilities.items():
            if not 0 <= float(value) <= 1:
                raise ValueError(
                    "Probability {}.{} must be between zero and one".format(
                        channel_name, stage
                    )
                )
    return config


def _contact_hash(channel: str, sequence: int) -> str:
    raw = "funnel-analytics-kit|synthetic|{}|{:06d}".format(channel, sequence)
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()[:20]


def _timestamp(value: Optional[datetime]) -> str:
    return "" if value is None else value.isoformat(sep=" ", timespec="seconds")


def _after(
    rng: random.Random,
    previous: Optional[datetime],
    minimum_hours: float,
    maximum_hours: float,
) -> Optional[datetime]:
    if previous is None:
        return None
    return previous + timedelta(hours=rng.uniform(minimum_hours, maximum_hours))


def _conditional_time(
    rng: random.Random,
    previous: Optional[datetime],
    probability: float,
    minimum_hours: float,
    maximum_hours: float,
) -> Optional[datetime]:
    if previous is None or rng.random() >= probability:
        return None
    return _after(rng, previous, minimum_hours, maximum_hours)


def _starting_time(rng: random.Random, start: datetime, end: datetime) -> datetime:
    total_seconds = int((end - start).total_seconds())
    return start + timedelta(seconds=rng.randrange(total_seconds))


def _terminal_outcome(
    rng: random.Random, won_at: Optional[datetime], latest_stage: datetime, cutoff: datetime
) -> str:
    if won_at is not None:
        return "won"
    if latest_stage < cutoff and rng.random() < 0.78:
        return "lost"
    return "open"


def _money(config: Mapping[str, Any], rng: random.Random) -> str:
    minimum = int(config["minimum_usd"])
    maximum = int(config["maximum_usd"])
    increment = int(config["increment_usd"])
    steps = (maximum - minimum) // increment
    return "{:.2f}".format(minimum + increment * rng.randint(0, steps))


def _write_csv(path: Path, fieldnames: Sequence[str], rows: Iterable[Mapping[str, Any]]) -> int:
    materialized = list(rows)
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames, lineterminator="\n")
        writer.writeheader()
        writer.writerows(materialized)
    return len(materialized)


def generate_dataset(
    config_path: Path = DEFAULT_CONFIG,
    output_dir: Path = DEFAULT_OUTPUT,
    seed_override: Optional[int] = None,
) -> Dict[str, int]:
    """Generate every raw CSV and return row counts keyed by filename."""
    config = load_calibration(Path(config_path))
    seed = int(config["seed"] if seed_override is None else seed_override)
    rng = random.Random(seed)
    period = config["period"]
    start = datetime.fromisoformat(str(period["start_date"]))
    end = start + timedelta(weeks=int(period["weeks"]))
    cutoff = end - timedelta(weeks=3)

    content_rows: List[Dict[str, Any]] = []
    outreach_rows: List[Dict[str, Any]] = []
    marketplace_rows: List[Dict[str, Any]] = []
    call_rows: List[Dict[str, Any]] = []
    revenue_rows: List[Dict[str, Any]] = []
    activity_sequence = 0
    call_sequence = 0
    revenue_sequence = 0

    content = config["channels"]["organic_content"]
    p = content["probabilities"]
    for sequence in range(1, int(content["contacts"]) + 1):
        contact = _contact_hash("organic_content", sequence)
        impression = _starting_time(rng, start, end)
        profile = _conditional_time(rng, impression, p["profile_view"], 1, 72)
        engagement = _conditional_time(rng, profile, p["engagement"], 1, 48)
        conversation = _conditional_time(
            rng, engagement, p["conversation_started"], 2, 96
        )
        qualified = _conditional_time(rng, conversation, p["qualified_lead"], 1, 72)
        booked = _conditional_time(rng, qualified, p["call_booked"], 2, 96)
        held = _conditional_time(rng, booked, p["call_held"], 12, 168)
        proposal = _conditional_time(rng, held, p["proposal_sent"], 2, 72)
        signed = _conditional_time(rng, proposal, p["client_signed"], 12, 240)

        content_rows.append(
            {
                "touch_id": "cnt_{:06d}".format(sequence),
                "contact_hash": contact,
                "channel": "organic_content",
                "content_asset": "synthetic_post_{:03d}".format(1 + sequence % 48),
                "impression_at": _timestamp(impression),
                "profile_view_at": _timestamp(profile),
                "engagement_at": _timestamp(engagement),
                "hours_spent": "{:.3f}".format(
                    rng.uniform(content["hours"]["minimum"], content["hours"]["maximum"])
                ),
            }
        )

        if conversation is not None:
            activity_sequence += 1
            latest = signed or proposal or held or booked or qualified or conversation
            outcome = _terminal_outcome(rng, signed, latest, cutoff)
            outreach_rows.append(
                {
                    "activity_id": "out_{:06d}".format(activity_sequence),
                    "contact_hash": contact,
                    "channel": "organic_content",
                    "outreach_sent_at": "",
                    "profile_view_at": "",
                    "engagement_at": "",
                    "conversation_started_at": _timestamp(conversation),
                    "qualified_at": _timestamp(qualified),
                    "proposal_sent_at": _timestamp(proposal),
                    "hours_spent": "{:.3f}".format(rng.uniform(0.05, 0.20)),
                    "outcome": outcome,
                }
            )
            if booked is not None:
                call_sequence += 1
                call_rows.append(
                    {
                        "call_id": "call_{:06d}".format(call_sequence),
                        "contact_hash": contact,
                        "channel": "organic_content",
                        "booked_at": _timestamp(booked),
                        "held_at": _timestamp(held),
                        "duration_minutes": rng.choice((0, 30, 45, 60)) if held else 0,
                        "hours_spent": "{:.3f}".format(rng.uniform(0.10, 1.25)),
                        "outcome": "held" if held else "no_show",
                    }
                )
            if signed is not None:
                revenue_sequence += 1
                revenue_rows.append(
                    {
                        "revenue_id": "rev_{:06d}".format(revenue_sequence),
                        "contact_hash": contact,
                        "channel": "organic_content",
                        "signed_at": _timestamp(signed),
                        "amount_usd": _money(config["revenue"], rng),
                        "status": "signed",
                    }
                )

    direct = config["channels"]["direct_message"]
    p = direct["probabilities"]
    for sequence in range(1, int(direct["contacts"]) + 1):
        contact = _contact_hash("direct_message", sequence)
        sent = _starting_time(rng, start, end)
        profile = _conditional_time(rng, sent, p["profile_view"], 1, 48)
        engagement = _conditional_time(rng, profile, p["engagement"], 1, 72)
        conversation = _conditional_time(
            rng, engagement, p["conversation_started"], 1, 96
        )
        qualified = _conditional_time(rng, conversation, p["qualified_lead"], 1, 72)
        booked = _conditional_time(rng, qualified, p["call_booked"], 2, 96)
        held = _conditional_time(rng, booked, p["call_held"], 12, 168)
        proposal = _conditional_time(rng, held, p["proposal_sent"], 2, 72)
        signed = _conditional_time(rng, proposal, p["client_signed"], 12, 240)
        latest = signed or proposal or held or booked or qualified or conversation or engagement or profile or sent
        outcome = _terminal_outcome(rng, signed, latest, cutoff)

        activity_sequence += 1
        outreach_rows.append(
            {
                "activity_id": "out_{:06d}".format(activity_sequence),
                "contact_hash": contact,
                "channel": "direct_message",
                "outreach_sent_at": _timestamp(sent),
                "profile_view_at": _timestamp(profile),
                "engagement_at": _timestamp(engagement),
                "conversation_started_at": _timestamp(conversation),
                "qualified_at": _timestamp(qualified),
                "proposal_sent_at": _timestamp(proposal),
                "hours_spent": "{:.3f}".format(
                    rng.uniform(direct["hours"]["minimum"], direct["hours"]["maximum"])
                ),
                "outcome": outcome,
            }
        )
        if booked is not None:
            call_sequence += 1
            call_rows.append(
                {
                    "call_id": "call_{:06d}".format(call_sequence),
                    "contact_hash": contact,
                    "channel": "direct_message",
                    "booked_at": _timestamp(booked),
                    "held_at": _timestamp(held),
                    "duration_minutes": rng.choice((0, 30, 45, 60)) if held else 0,
                    "hours_spent": "{:.3f}".format(rng.uniform(0.10, 1.25)),
                    "outcome": "held" if held else "no_show",
                }
            )
        if signed is not None:
            revenue_sequence += 1
            revenue_rows.append(
                {
                    "revenue_id": "rev_{:06d}".format(revenue_sequence),
                    "contact_hash": contact,
                    "channel": "direct_message",
                    "signed_at": _timestamp(signed),
                    "amount_usd": _money(config["revenue"], rng),
                    "status": "signed",
                }
            )

    marketplace = config["channels"]["services_marketplace"]
    p = marketplace["probabilities"]
    for sequence in range(1, int(marketplace["contacts"]) + 1):
        contact = _contact_hash("services_marketplace", sequence)
        proposal = _starting_time(rng, start, end)
        reply = _conditional_time(rng, proposal, p["reply"], 2, 168)
        interview = _conditional_time(rng, reply, p["interview"], 12, 240)
        hired = _conditional_time(rng, interview, p["hired"], 12, 240)
        latest = hired or interview or reply or proposal
        outcome = _terminal_outcome(rng, hired, latest, cutoff)
        marketplace_rows.append(
            {
                "proposal_id": "mkt_{:06d}".format(sequence),
                "contact_hash": contact,
                "channel": "services_marketplace",
                "proposal_sent_at": _timestamp(proposal),
                "replied_at": _timestamp(reply),
                "interview_at": _timestamp(interview),
                "hired_at": _timestamp(hired),
                "hours_spent": "{:.3f}".format(
                    rng.uniform(
                        marketplace["hours"]["minimum"], marketplace["hours"]["maximum"]
                    )
                ),
                "outcome": outcome,
            }
        )
        if hired is not None:
            revenue_sequence += 1
            revenue_rows.append(
                {
                    "revenue_id": "rev_{:06d}".format(revenue_sequence),
                    "contact_hash": contact,
                    "channel": "services_marketplace",
                    "signed_at": _timestamp(hired),
                    "amount_usd": _money(config["revenue"], rng),
                    "status": "signed",
                }
            )

    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    rows_by_file = {
        "content_performance.csv": sorted(content_rows, key=lambda row: row["touch_id"]),
        "outreach_activity.csv": sorted(outreach_rows, key=lambda row: row["activity_id"]),
        "marketplace_proposals.csv": sorted(
            marketplace_rows, key=lambda row: row["proposal_id"]
        ),
        "calls.csv": sorted(call_rows, key=lambda row: row["call_id"]),
        "revenue.csv": sorted(revenue_rows, key=lambda row: row["revenue_id"]),
    }
    counts = {}
    for filename, rows in rows_by_file.items():
        counts[filename] = _write_csv(output_dir / filename, CSV_FIELDS[filename], rows)
    return counts


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--seed",
        type=int,
        default=int(os.environ.get("FUNNEL_SEED", "20250805")),
        help="Override the documented deterministic seed.",
    )
    return parser.parse_args()


def main() -> int:
    args = _parse_args()
    counts = generate_dataset(args.config, args.output_dir, args.seed)
    print("Synthetic raw data generated with seed {}:".format(args.seed))
    for filename in CSV_FIELDS:
        print("  {:32s} {:6d} rows".format(filename, counts[filename]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
