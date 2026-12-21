# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

Dagster pipeline that turns vessel input data (spreadsheets, time series) into RDF following the [TwinShip ontology](https://github.com/twinship-eu/twinship-ontology), validates it with SHACL and loads it into GraphDB (one repository per vessel, Keycloak-secured). Python 3.11, managed with `uv`.

## Commands

```bash
uv sync                                   # install
uv run dagster dev                        # local Dagster UI at http://localhost:3000
uv run pytest                             # tests (data/ only; tests needing other input are skipped)
uv run --env-file .env pytest             # also uses TWINSHIP_VESSEL_DATA_DIR from .env
uv run pytest tests/test_graphdb.py -k named   # single test file / test
uv run ruff check . && uv run ruff format --check .
uvx --from 'reuse[charset-normalizer]' reuse lint
docker compose up -d --build              # full stack: Keycloak, GraphDB, Postgres, Dagster
scripts/sync_ontology.sh <tag>            # update ontology/ and shacl/twinship/ from a twinship-ontology release
```

CI (`.github/workflows/ci.yml`) runs ruff, ruff format and pytest on PRs to `develop` and `main`. A PR that changes only documentation runs ruff and the hook tests; the job still runs, so it can be required. A second workflow, `.github/workflows/secret-scan.yml` (job `gitleaks`), scans the commits of each pull request into `develop` or `main` for secrets; it is advisory, not a required check.

## Architecture

- `twinship_harmonisation/`: pure RDF library, layered `low_level` (triple builders) → `mid_level` (components) → `high_level` (`harmonise_twinship_vessel`).
- `dagster_pipeline/assets/harmonisation.py`: partitioned by vessel (dynamic partitions registered by `sensors.py`): `spreadsheet_data` → extracted/validated JSON → `vessel_rdf_graph` → `vessel_ttl` + `shacl_validation_report` → `graphdb_upload` → `sparql_summary`. `full_pipeline` selects all assets, so new assets join it automatically.
- `vessel_rdf_graph` also adds `data/RoRo Futuristic Vessel Operational Modes.ttl` (hand-written engine, draft and trim modes and vessel speed bins, values from the designers) to the futuristic vessel's graph. New `tws:` types written by the pipeline must be added to `KnownTypeShape` in `shacl/pipeline/connections.ttl`, or SHACL fails. The SHACL validator also reads the types and labels of the ontology's named individuals (`ontology_individuals` in `dagster_pipeline/resources/`), so data can refer to `tws:SOG` or a fuel without repeating its type.
- `dagster_pipeline/assets/futuristic_voyages.py`: futuristic-vessel-only patch that loads voyages into the vessel's repository after `graphdb_upload`. To be reworked for other input (time series should move to a time-series database with OBDA).
- GraphDB layout: repository per vessel with named graphs `https://twin-ship.eu/graphs/<vessel>/{ontology,components,voyages}`; each asset replaces only its own graph. Individuals are under `https://twin-ship.eu/individuals/<vessel>/`.
- `ontology/` and `shacl/twinship/` are synced copies of a twinship-ontology release (pinned in `ontology/VERSION` with a SHA-256 checksum per file); never edit by hand: `tests/test_ontology_copy.py` fails on any changed, added or missing file. Change the ontology in twinship-ontology, merge it there, then sync; the script refuses commits that aren't on `origin/main` or `origin/develop`. Pipeline-only shapes live in `shacl/pipeline/`. The GraphDB import list is read from `ontology/catalog-v001.xml`.

## Rules

- **Confidential data never goes into the repository.** `data/` holds only the public futuristic vessel data. Other vessel input is read from `TWINSHIP_VESSEL_DATA_DIR` (set in `.env`, defaults to `data/`). Do not name other vessels or operators in new code, docs, commit messages or PR descriptions.
- Unknown values are omitted (no triple), never written as `-1`. The source spreadsheets use `-1` for unknown; `clean_value` maps it to `None`.
- No credentials in tracked files: secrets come from `.env` (template `.env.example`); Keycloak users are defined in `keycloak/twinship-realm.json.template`.
- Branches: work on a branch from `develop` (`feature/`, `fix/`, `docs/`, `refactor/` or `chore/`) and open PRs into `develop`. `main` only receives release PRs from `develop` (merge commit, not squash), approved by the maintainer.
- Releases: bump `version` in `pyproject.toml`, `pipeline_version` in `dagster_pipeline/assets/harmonisation.py` and `uv.lock` (`uv lock`) by a PR into `develop` before the release PR; after merging, tag `vX.Y.Z` on `main`: an annotated tag ("Version X.Y.Z" and one short paragraph), then a GitHub release from it (`gh release create vX.Y.Z --verify-tag --notes-from-tag`). `main` is not merged back: the version is already on `develop`, and the ruleset requires a PR into `main`.
- Versioning: Semantic Versioning, independent of `twinship-ontology` (the numbers don't move together). Each release pins an ontology tag in `ontology/VERSION` and names it in the tag message ("Targets twinship-ontology vX.Y.Z"). Before 1.0, breaking changes (renamed or removed outputs, new required input) and additions (assets, outputs, a re-pin to a new minor or major ontology release) raise the minor version; code and doc fixes, and a re-pin to an ontology patch release, raise the patch version. From 1.0, breaking changes raise the major version.
- **Never push or merge without explicit approval from a person,** given for that specific change, and never commit on `develop` or `main`. On a work branch an agent may make a plain `git commit` without asking when the commit is small and within the task, stages only its own files, leaves the rest of the working tree alone, touches no protected path and deletes nothing. Protected: CI, hooks, agent configuration, dependencies, secrets, and the paths in `.claude/commit-guard-protected.txt` (the rules, the ontology copy and its sync, deployment and realm configuration, licence files, the checks' own tests, `data/`). A hook (`.claude/hooks/commit-guard.sh`, needs `jq`) checks the mechanical conditions (everything staged, no ignored file, no protected path, no deletion) and asks a person in a confirmation prompt about any other commit (`-a`, `-F`, `--amend`, `--no-verify`, a heredoc message, a protected path, a deletion), giving the reason: the agent may run such a commit and the person approves or rejects it in the prompt, instead of being told to commit by hand; before running it, the agent shows the staged diff, as the prompt gives only the first reason, and where no confirmation prompt reaches a person (headless, a background agent) it stages the change and proposes the commit message, but doesn't commit; whether a commit is small and within the task stays the agent's duty. On `develop` and `main` it denies a plain `git commit` and asks a person about any other command that contains one (chained, after a branch switch, with `git -C`, or only mentioning the words); this is best effort, as it reads the command's text. Staging files and proposing a commit message is always fine. An approval covers only the changes shown at the time.
- **Commits are authored by the person running the session.** The agent is a co-author in the trailer (`Co-Authored-By`), and never sets its own author or committer.
- **Files listed in `.claude/standard.lock` are copies of the development standard** (the reviewer agent, the hooks and their tests): don't edit them here, as a test fails if one changes. Report a real error to the maintainer, who fixes the standard first.
- Before opening a PR, run the `pr-reviewer` agent (`.claude/agents/pr-reviewer.md`, on Sonnet by default, Fable for the triggers in the guidelines) on the branch and fix or answer its findings. When opening the PR, post its report as the first comment, with a status line and how each finding was handled; checks and procedure in `docs/review-guidelines.md`.
- Docker tests that need a clean state should use separate volumes rather than the developer's `twinship-data-pipeline_*` volumes.

See `README.md` for setup, logins and configuration, and `docs/futuristic-vessel.md` for the futuristic vessel data.
