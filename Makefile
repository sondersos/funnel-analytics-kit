SHELL := /bin/bash

PYTHON ?= python3
VENV := .venv
VENV_PYTHON := $(VENV)/bin/python
DBT := $(VENV)/bin/dbt
PYTEST := $(VENV)/bin/pytest
INSTALL_STAMP := $(VENV)/.funnel-analytics-installed
DBT_PROFILE := .dbt/profiles.yml
WAREHOUSE := $(CURDIR)/data/warehouse/funnel.duckdb
RAW_DIR := $(CURDIR)/data/raw
DBT_ARGS := --project-dir $(CURDIR)/transform --profiles-dir $(CURDIR)/.dbt --target dev

.DEFAULT_GOAL := help

.PHONY: help bootstrap seed ingest build test docs dashboard demo clean

help:
	@echo "funnel-analytics-kit targets"
	@echo "  make seed       Regenerate deterministic synthetic raw CSVs"
	@echo "  make ingest     Load checked-in raw CSVs into DuckDB"
	@echo "  make build      Load raw data and run the complete dbt build"
	@echo "  make test       Run dbt build, pytest, and an explicit dbt test pass"
	@echo "  make dashboard  Build Evidence when the dashboard package is present"
	@echo "  make demo       Bootstrap and verify the complete local demo"

$(INSTALL_STAMP): pyproject.toml
	$(PYTHON) -m venv $(VENV)
	$(VENV_PYTHON) -m pip install --upgrade pip
	$(VENV_PYTHON) -m pip install -e ".[dev]"
	@touch $(INSTALL_STAMP)

$(DBT_PROFILE): transform/profiles.yml.example
	@mkdir -p .dbt
	@cp transform/profiles.yml.example $(DBT_PROFILE)

bootstrap: $(INSTALL_STAMP) $(DBT_PROFILE)

seed: $(INSTALL_STAMP)
	FUNNEL_SEED="$${FUNNEL_SEED:-20250805}" $(VENV_PYTHON) generator/generate_synthetic_data.py --output-dir $(RAW_DIR)

ingest: $(INSTALL_STAMP)
	$(VENV_PYTHON) ingestion/load_raw.py --raw-dir $(RAW_DIR) --database $(WAREHOUSE)

build: ingest $(DBT_PROFILE)
	FUNNEL_DUCKDB_PATH=$(WAREHOUSE) $(DBT) build $(DBT_ARGS)

test: build
	$(PYTEST)
	FUNNEL_DUCKDB_PATH=$(WAREHOUSE) $(DBT) test $(DBT_ARGS)

docs: $(INSTALL_STAMP) $(DBT_PROFILE)
	FUNNEL_DUCKDB_PATH=$(WAREHOUSE) $(DBT) docs generate $(DBT_ARGS)

dashboard:
	@if [ -f dashboard/package.json ]; then \
		if [ -f dashboard/package-lock.json ]; then \
			npm --prefix dashboard ci; \
		else \
			npm --prefix dashboard install --package-lock=false; \
		fi; \
		npm --prefix dashboard run sources:strict; \
		npm --prefix dashboard run build:strict; \
	else \
		echo "dashboard/package.json is not present; dashboard build is deferred to its owning integration."; \
	fi

demo: bootstrap
	bash scripts/demo.sh

clean:
	@rm -f data/warehouse/funnel.duckdb data/warehouse/funnel.duckdb.wal
	@rm -rf transform/target transform/logs .pytest_cache
