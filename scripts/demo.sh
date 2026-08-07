#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

echo "[1/5] Generating deterministic synthetic sources"
make --no-print-directory seed

echo "[2/5] Loading DuckDB and building dbt models/tests"
make --no-print-directory build

echo "[3/5] Running Python and explicit dbt test suites"
"$repo_root/.venv/bin/pytest"
FUNNEL_DUCKDB_PATH="$repo_root/data/warehouse/funnel.duckdb" \
  "$repo_root/.venv/bin/dbt" test \
  --project-dir "$repo_root/transform" \
  --profiles-dir "$repo_root/.dbt" \
  --target dev

echo "[4/5] Generating dbt documentation artifacts"
make --no-print-directory docs

echo "[5/5] Building the dashboard integration when present"
make --no-print-directory dashboard

echo "Local funnel analytics demo completed successfully."
