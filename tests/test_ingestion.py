from __future__ import annotations

import csv
import shutil
from pathlib import Path

import duckdb
import pytest
import yaml

from generator.generate_synthetic_data import generate_dataset
from ingestion.load_raw import load_raw_sources, load_source_contract


REPO_ROOT = Path(__file__).resolve().parents[1]
CALIBRATION = REPO_ROOT / "generator" / "calibration.yml"
SOURCE_CONTRACT = REPO_ROOT / "ingestion" / "sources.yml"


@pytest.fixture()
def generated_raw(tmp_path: Path) -> Path:
    raw_dir = tmp_path / "raw"
    generate_dataset(CALIBRATION, raw_dir)
    return raw_dir


def _csv_count(path: Path) -> int:
    with path.open("r", encoding="utf-8", newline="") as handle:
        return sum(1 for _ in csv.reader(handle)) - 1


def test_load_raw_sources_reconciles_all_csv_row_counts(
    generated_raw: Path, tmp_path: Path
) -> None:
    database = tmp_path / "warehouse" / "test.duckdb"
    counts = load_raw_sources(SOURCE_CONTRACT, generated_raw, database)
    sources = load_source_contract(SOURCE_CONTRACT)

    assert set(counts) == {source["table"] for source in sources}
    for source in sources:
        assert counts[source["table"]] == _csv_count(generated_raw / source["file"])


def test_loaded_tables_use_declared_types(generated_raw: Path, tmp_path: Path) -> None:
    database = tmp_path / "typed.duckdb"
    load_raw_sources(SOURCE_CONTRACT, generated_raw, database)
    with duckdb.connect(str(database), read_only=True) as connection:
        content_types = {
            row[0]: row[1]
            for row in connection.execute("describe raw.content_performance").fetchall()
        }
        revenue_types = {
            row[0]: row[1]
            for row in connection.execute("describe raw.revenue").fetchall()
        }

    assert content_types["impression_at"] == "TIMESTAMP"
    assert content_types["hours_spent"] == "DOUBLE"
    assert revenue_types["amount_usd"] == "DOUBLE"


def test_loader_is_idempotent(generated_raw: Path, tmp_path: Path) -> None:
    database = tmp_path / "idempotent.duckdb"
    first = load_raw_sources(SOURCE_CONTRACT, generated_raw, database)
    second = load_raw_sources(SOURCE_CONTRACT, generated_raw, database)
    assert first == second


def test_loader_preserves_nullable_stage_timestamps(
    generated_raw: Path, tmp_path: Path
) -> None:
    database = tmp_path / "nulls.duckdb"
    load_raw_sources(SOURCE_CONTRACT, generated_raw, database)
    with duckdb.connect(str(database), read_only=True) as connection:
        null_count = connection.execute(
            "select count(*) from raw.content_performance where profile_view_at is null"
        ).fetchone()[0]
        total = connection.execute(
            "select count(*) from raw.content_performance"
        ).fetchone()[0]
    assert 0 < null_count < total


def test_loader_rejects_header_drift_without_partial_commit(
    generated_raw: Path, tmp_path: Path
) -> None:
    broken_raw = tmp_path / "broken"
    shutil.copytree(generated_raw, broken_raw)
    content_path = broken_raw / "content_performance.csv"
    lines = content_path.read_text(encoding="utf-8").splitlines()
    lines[0] = lines[0].replace("touch_id", "unexpected_id")
    content_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    database = tmp_path / "rollback.duckdb"

    with pytest.raises(ValueError, match="Header mismatch"):
        load_raw_sources(SOURCE_CONTRACT, broken_raw, database)

    with duckdb.connect(str(database), read_only=True) as connection:
        tables = connection.execute(
            "select table_name from information_schema.tables where table_schema = 'raw'"
        ).fetchall()
    assert tables == []


def test_loader_rejects_missing_source(generated_raw: Path, tmp_path: Path) -> None:
    incomplete = tmp_path / "incomplete"
    shutil.copytree(generated_raw, incomplete)
    (incomplete / "calls.csv").unlink()
    with pytest.raises(FileNotFoundError, match="calls.csv"):
        load_raw_sources(SOURCE_CONTRACT, incomplete, tmp_path / "missing.duckdb")


def test_contract_rejects_unsafe_table_identifiers(tmp_path: Path) -> None:
    contract = yaml.safe_load(SOURCE_CONTRACT.read_text(encoding="utf-8"))
    contract["sources"][0]["table"] = "content; drop schema raw"
    bad_contract = tmp_path / "sources.yml"
    bad_contract.write_text(yaml.safe_dump(contract, sort_keys=False), encoding="utf-8")

    with pytest.raises(ValueError, match="Unsafe table identifier"):
        load_source_contract(bad_contract)
