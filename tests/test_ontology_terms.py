"""Every TwinShip term the pipeline writes must exist in the synced ontology copy.

A renamed or removed term in a new ontology release fails here, before a rerun.
"""

import re
from pathlib import Path

from rdflib import Graph

REPO_ROOT = Path(__file__).resolve().parents[1]
NS = "https://twin-ship.eu/twinship#"
CODE_DIRS = ("twinship_harmonisation", "dagster_pipeline")


def _ontology_terms() -> set[str]:
    g = Graph()
    for path in (REPO_ROOT / "ontology").rglob("*.ttl"):
        g.parse(path)
    return {str(s)[len(NS) :] for s in g.subjects() if str(s).startswith(NS)}


def _used_terms() -> dict[str, list[str]]:
    used: dict[str, list[str]] = {}
    for d in CODE_DIRS:
        for path in (REPO_ROOT / d).rglob("*.py"):
            text = path.read_text(encoding="utf-8")
            for name in set(re.findall(r"TWINSHIP\.(\w+)", text)):
                used.setdefault(name, []).append(str(path.relative_to(REPO_ROOT)))
    return used


def test_used_terms_exist_in_ontology():
    known = _ontology_terms()
    missing = {name: files for name, files in _used_terms().items() if name not in known}
    assert not missing, f"terms not in the ontology copy: {missing}"
