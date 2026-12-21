# Review guidelines

What a review of a pull request checks before it is approved. The guidelines are for everyone who reviews: a person, the reviewer agent ([`.claude/agents/pr-reviewer.md`](../.claude/agents/pr-reviewer.md)) or another agent. Authors can use them to check their own work first. Most rules are in [CLAUDE.md](../CLAUDE.md); a few checks (addresses, writing, branches) are stated only here.

## Procedure

- **The reviewer agent:** a Claude Code session runs the reviewer agent on every branch before it opens the pull request, for example by asking Claude Code to "run the pr-reviewer agent on branch <name>". It reads the change and reports findings; a hook (`.claude/hooks/readonly-bash.sh`, which needs `jq`) allows it only commands that read. It runs on the review tier the change needs: by default *Standard*, Claude Sonnet at high effort (`model: sonnet`, `effort: high` in the agent file); *Light* (Sonnet, medium effort) for a change to documentation only, never for a protected path (the built-in list in `.claude/hooks/commit-guard.sh` and `.claude/commit-guard-protected.txt`: among them the rules, agent configuration, hooks, CI and dependencies); *Deep* (Claude Fable, high effort) when the change touches the mapping to the ontology or the RDF it produces (`twinship_harmonisation/`, `dagster_pipeline/assets/`, `shacl/pipeline/`, or the ontology copy in `ontology/` and `shacl/twinship/`). The session sets *Light* or *Deep* for that run, and the first comment names the model and effort used; don't set `CLAUDE_CODE_EFFORT_LEVEL`, which overrides the agent's effort. The reviewer is usually a different model from the one that wrote the change; if the author used the same model, say so in the pull request.
- **The author fixes what holds up** before opening the pull request, and answers the rest.
- **The review is posted** as the first comment on the pull request, once it is opened. The comment starts with a status line that counts the findings and how they were handled, for example *7 findings (2 must fix, 4 should fix, 1 for a maintainer): 6 fixed, 1 answered; no decision open*, or says which decisions are open. Then the findings as the reviewer numbered them, each on one line with its answer at the end: `→ fixed (<commit>)`, `→ not a problem: <reason>` or `→ open: <decision>`; anything quoted that may not be in the repository (see the confidentiality rules below) is described instead, for example "a real project name". A review without findings is posted too, as one line. The description gets one line: who reviewed, on which model and effort, and that the report is in the comments. A re-review is a new comment, by delta and once: only when a fix resolves a must fix or changes logic, a script or the hook (the author's session checks other fixes against the diff); the agent gets the earlier report, the answers and the commit the earlier review read, and reports one line per earlier finding and new findings in the fix commits only. A third round only if the second finds a must fix, and a maintainer decides.
- **Posting is part of opening the pull request:** a Claude Code session asked to open one also posts the review (`gh pr comment <number> --body-file <file>`). Without access, it gives the author the text to paste.
- **Without Claude Code,** check your own pull request against these guidelines and ask the maintainer to run the reviewer agent and post its report before approving it.
- The review is advisory: CI (`lint-and-test`, required on `develop` and `main`) is the required check, and the maintainer approves. Claude Code sessions always run the agent (`CLAUDE.md`).

## How to review

- **Read the diff and the files around it,** not only the description. Check every claim against the change: a finding you haven't verified is a question, not a finding.
- **Report what is wrong or missing, briefly.** A finding is one line: file and line, what is wrong, the fix. A second line only for a must fix whose risk is not obvious.
- **Check that the right checks were run:** the README's *Checks* table, by what changed, against the description and CI; before the pull request exists, a heavy check CI runs is left to CI.
- **Scale to the change:** documentation only gets a documentation review (facts, links, consistency with the code, at most three findings), except a protected path; code, shapes, scripts, CI, hooks, data and protected paths get the full review.
- **Number the findings continuously across the groups,** so each is answered by one number.
- **Read in full where a change needs context,** for example the whole asset when a step changes.
- **Rank the findings:**
  - **must fix:** a bug, a broken rule below, a missing piece the pull request needs;
  - **should fix:** a real problem, but not blocking;
  - **for a maintainer:** a question to clarify, or a choice that the requirements and decisions don't settle, with the options.
- **At most five findings,** the most serious first. If more qualify, end with "N further minor findings, on request". Merge findings with one cause; leave out wording, style and taste unless a rule names them.
- **No praise, no summary of the change.** A typical report is under 150 words; a clean one is one line, `No findings (<model>, <effort>).` *Not checked* lists only what could not be checked.
- **Leave out taste.** Wording and style only count where a rule below says so.
- **"No findings" is a valid result.** Don't pad the review.

## Already checked by CI

The `lint-and-test` workflow runs `ruff check`, `ruff format --check` and `pytest` (tests that need input outside `data/` are skipped). A pull request that changes only documentation runs only ruff and the hook tests; any other file runs everything. REUSE lint is not in CI: a new file type or folder needs a check that `REUSE.toml` covers it. The `Secret scan` workflow runs gitleaks over the pull request's commits (advisory).

## What to check

### 1. Correctness

- The change does what the description says, and nothing it doesn't mention.
- The RDF follows the [TwinShip ontology](https://github.com/twinship-eu/twinship-ontology): the right classes and properties, `tw…` data properties with the datatype of their `rdfs:range`, IRIs under `https://twin-ship.eu/individuals/<vessel>/`.
- Unknown values are omitted, never written as `-1` or another sentinel; spreadsheet `-1` goes through `clean_value`.
- Tests cover the change, including edge cases (empty cells, a vessel without a component, several engines of one kind). Expected results change only on purpose, and the description says why.

### 2. What the pull request includes

- The checks for what changed were run, and are listed in the description.
- `README.md`, `CLAUDE.md` and `docs/` match the change: commands, assets, environment variables, the GraphDB layout.
- The pull request targets `develop` (or `main` for a release), from a short-lived branch. A release's version bump goes into `develop` by its own PR before the release PR: `pyproject.toml`, `pipeline_version` (`dagster_pipeline/assets/harmonisation.py`) and `uv.lock` (`uv lock`; CI's `uv sync --frozen` doesn't notice a stale lock). Nothing is committed on `main` and `main` is not merged back; the tag is set there after merging.

### 3. The ontology copy

- `ontology/` and `shacl/twinship/` change only through `scripts/sync_ontology.sh`, together with `ontology/VERSION`, and the description names the twinship-ontology tag or commit. Any other change there is a finding: it belongs in twinship-ontology.
- After a sync, the futuristic vessel still validates, and changed results are explained.

### 4. The pipeline

- Dagster assets stay in the chain `spreadsheet_data` → … → `graphdb_upload` → `sparql_summary`; a new asset joins `full_pipeline` and is partitioned by vessel where it handles one vessel's data.
- Named graphs (`https://twin-ship.eu/graphs/<vessel>/{ontology,components,voyages}`): `graphdb_upload` replaces `ontology` and `components` (and clears the default graph), `futuristic_voyage_upload` replaces `voyages`; no asset clears another asset's graph.
- A new `tws:` type the pipeline writes is in `KnownTypeShape` (`shacl/pipeline/connections.ttl`). Pipeline-only shapes stay in `shacl/pipeline/`.
- Futuristic-vessel-only code stays behind a futuristic-vessel check (`is_futuristic`, the `FV` prefix, the `futuristic-vessel` partition) and doesn't affect other vessels.
- Docker tests that need a clean state use their own volumes, not the developer's `twinship-data-pipeline_*` volumes.

### 5. Confidentiality

- **Confidential vessel data never enters the repository.** `data/` holds only the public futuristic vessel data; other input is read from `TWINSHIP_VESSEL_DATA_DIR`. No other vessel's values, file names or identifiers in code, tests, fixtures, docs, commit messages or the description.
- No secrets: no passwords, tokens or Keycloak client secrets; secrets come from `.env` (template `.env.example`), and the realm template holds no real credentials.
- No internal addresses (servers, deployment-specific GraphDB repositories).
- Nothing refers to notes or documents outside the repository that readers can't open.

### 6. Licences

- Contributions come in under the repository's terms (`REUSE.toml`): code, deployment, `README.md`, `CLAUDE.md`, `.github/` and `.claude/` MIT; data, shapes, `docs/` and the TwinShip ontology copy CC BY 4.0. Third-party files under `ontology/external/` and `ontology/vocabularies/` keep their own licences. A new file type or folder is covered by `REUSE.toml`.
- Third-party material only where its licence allows, with its attribution (for example the Copernicus weather columns of the voyage data).

### 7. Writing

- Documentation is in English, plain and short, and describes the current state.
