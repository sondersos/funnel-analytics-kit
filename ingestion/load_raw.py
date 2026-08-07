#!/usr/bin/env python3
"""Validate source CSV contracts and load them into DuckDB's raw schema."""

from __future__ import annotations

import argparse
import csv
import re
from pathlib import Path
from typing import Any, Dict, List, Mapping, Optional

import duckdb
import yaml


REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CONFIG = Path(__file__).with_name("sources.yml")
DEFAULT_RAW_DIR = REPO_ROOT / "data" / "raw"
DEFAULT_DATABASE = REPO_ROOT / "data" / "warehouse" / "funnel.duckdb"
IDENTIFIER = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
ALLOWED_TYPES = {"VARCHAR", "TIMESTAMP", "DOUBLE", "INTEGER", "BIGINT", "DATE"}


def _validated_identifier(value: str, kind: str) -> str:
    if not IDENTIFIER.fullmatch(value):
        raise ValueError("Unsafe {} identifier: {!r}".format(kind, value))
    return value


def load_source_contract(path: Path) -> List[Mapping[str, Any]]:
    with Path(path).open("r", encoding="utf-8") as handle:
        config = yaml.safe_load(handle)
    sources = config.get("sources") if isinstance(config, dict) else None
    if not isinstance(sources, list) or not sources:
        raise ValueError("sources.yml must define at least one source")
    for source in sources:
        _validated_identifier(str(source.get("table", "")), "table")
        columns = source.get("columns")
        if not isinstance(columns, dict) or not columns:
            raise ValueError("Each source must define an ordered columns mapping")
        for column, data_type in columns.items():
            _validated_identifier(str(column), "column")
            if str(data_type).upper() not in ALLOWED_TYPES:
                raise ValueError("Unsupported type {!r} for {}".format(data_type, column))
    return sources


def _read_header(path: Path) -> List[str]:
    with path.open("r", encoding="utf-8", newline="") as handle:
        reader = csv.reader(handle)
        try:
            return next(reader)
        except StopIteration as exc:
            raise ValueError("Source CSV is empty: {}".format(path)) from exc


def _validate_header(path: Path, expected: List[str]) -> None:
    actual = _read_header(path)
    if actual != expected:
        raise ValueError(
            "Header mismatch for {}. Expected {!r}, found {!r}".format(
                path.name, expected, actual
            )
        )


def load_raw_sources(
    config_path: Path = DEFAULT_CONFIG,
    raw_dir: Path = DEFAULT_RAW_DIR,
    database_path: Path = DEFAULT_DATABASE,
) -> Dict[str, int]:
    """Load all configured CSVs in one transaction and return table row counts."""
    sources = load_source_contract(Path(config_path))
    raw_dir = Path(raw_dir)
    database_path = Path(database_path)
    database_path.parent.mkdir(parents=True, exist_ok=True)
    connection = duckdb.connect(str(database_path))
    counts: Dict[str, int] = {}
    try:
        connection.execute("BEGIN TRANSACTION")
        connection.execute("CREATE SCHEMA IF NOT EXISTS raw")
        for source in sources:
            table = _validated_identifier(str(source["table"]), "table")
            file_path = raw_dir / str(source["file"])
            if not file_path.is_file():
                raise FileNotFoundError("Configured source is missing: {}".format(file_path))
            columns = source["columns"]
            expected = [str(column) for column in columns]
            _validate_header(file_path, expected)
            select_list = ", ".join(
                'CAST("{}" AS {}) AS "{}"'.format(
                    column, str(data_type).upper(), column
                )
                for column, data_type in columns.items()
            )
            connection.execute('DROP TABLE IF EXISTS raw."{}"'.format(table))
            connection.execute(
                'CREATE TABLE raw."{}" AS '
                "SELECT {} FROM read_csv(?, header = true, all_varchar = true, nullstr = '')".format(
                    table, select_list
                ),
                [str(file_path)],
            )
            count = connection.execute(
                'SELECT count(*) FROM raw."{}"'.format(table)
            ).fetchone()[0]
            counts[table] = int(count)
        connection.execute("COMMIT")
    except Exception:
        connection.execute("ROLLBACK")
        raise
    finally:
        connection.close()
    return counts


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR)
    parser.add_argument("--database", type=Path, default=DEFAULT_DATABASE)
    return parser.parse_args()


def main() -> int:
    args = _parse_args()
    counts = load_raw_sources(args.config, args.raw_dir, args.database)
    print("Loaded DuckDB raw tables into {}:".format(args.database))
    for table in counts:
        print("  raw.{:28s} {:6d} rows".format(table, counts[table]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

