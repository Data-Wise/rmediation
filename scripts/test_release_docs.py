#!/usr/bin/env python3
"""Tests of scripts/check-release-docs.py on a small package: a clean one passes, and each planted defect is found."""
import importlib.util
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("check_release_docs", HERE / "check-release-docs.py")
docs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(docs)
docs.NOT_IN_ARTICLES = {"old_name": "superseded"}

CLEAN = {
    "DESCRIPTION": "Package: RMediation\nVersion: 2.1.0\nSuggests:\n    medfit (>= 0.8.0)\n",
    "NEWS.md": "# RMediation 2.1.0 (2027-01-01)\n\nneeds a medfit later than 0.1.0 (history, not checked)\n\n# RMediation 2.0.0\n",
    "CITATION.cff": "cff-version: 1.2.0\nversion: 2.1.0\n",
    "README.md": "### From GitHub (release 2.1.0)\n\npak::pak(\"Data-Wise/rmediation@v2.1.0\")\n"
                 "remotes::install_github(\"Data-Wise/rmediation\", ref = \"v2.1.0\")\nmedfit 0.9.0 or later; `shown()`\n",
    "CLAUDE.md": "The\nlatest GitHub release is 2.1.0 (x)\n",
    "NAMESPACE": "export(shown)\nexport(old_name)\nS3method(print,x)\n",
    "R/a.R": "stop(\"it needs medfit 0.9.0 or later\")\n",
    "vignettes/a.Rmd": "`medfit` (>= 0.8.0), and CRAN has medfit 0.21.3\n",
    "vignettes/articles/roadmap.Rmd": "GitHub is two releases ahead, at 2.1.0.\n",
}
failed = 0


def expect(label, changes, *wanted, released=False):
    """The problems of CLEAN with `changes` are exactly those that hold the `wanted` texts, in any order."""
    global failed
    with tempfile.TemporaryDirectory() as folder:
        for name, text in {**CLEAN, **changes}.items():
            path = Path(folder) / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        got = docs.find(Path(folder).resolve(), released)
    ok = len(got) == len(wanted) and all(any(w in g for g in got) for w in wanted)
    print(("ok   " if ok else "FAIL ") + label)
    if not ok:
        failed = 1
        print("  got:", *got, sep="\n    ")


def swap(name, old, new):
    assert old in CLEAN[name], (name, old)
    return {name: CLEAN[name].replace(old, new)}


expect("a clean package", {})
expect("a clean package for a release", {}, released=True)
expect("NEWS without the new version", swap("NEWS.md", "# RMediation 2.1.0 (2027-01-01)", "# RMediation 1.9.0"), "NEWS.md:1: the newest")
expect("an old CITATION.cff", swap("CITATION.cff", "\nversion: 2.1.0", "\nversion: 2.0.0"), "CITATION.cff:2")
expect("an old README heading", swap("README.md", "release 2.1.0", "release 2.0.0"), "README.md:1")
expect("a README heading that is gone", swap("README.md", "### From GitHub (release 2.1.0)", "### GitHub"), "not found")
expect("an old pak command", swap("README.md", "@v2.1.0", "@v2.0.0"), "README.md:3: installs v2.0.0")
expect("an old remotes command", swap("README.md", "\"v2.1.0\"", "\"v2.0.0\""), "README.md:4: installs v2.0.0")
expect("a command for a development version", swap("README.md", "@v2.1.0", "@v2.1.0.9000"), "README.md:3: installs v2.1.0.9000")
expect("a command without a tag", swap("README.md", "@v2.1.0", ""), "no pak command")
expect("the wrong medfit for nde", swap("README.md", "`shown()`", "`shown()`\n`\"nde\"` needs medfit 0.8.0 or later"),
       "README.md:6: asks for medfit 0.8.0 for \"nde\"")
expect("the same on the next line", swap("README.md", "`shown()`", "`shown()`\n`\"nde\"` needs\nmedfit 0.8.0 or later"),
       "README.md:7: asks for medfit 0.8.0 for \"nde\"")
expect("two requirements in one sentence", swap("README.md", "`shown()`",
       "`shown()`\nThe test needs medfit 0.8.0 or later, `\"nde\"` needs medfit 0.9.0 or later, and mbco() medfit 0.8.0 or later"))
expect("a command for a release candidate", swap("README.md", "@v2.1.0", "@v2.1.0-rc1"), "README.md:3: installs v2.1.0-rc1")
expect("an old release in CLAUDE.md", swap("CLAUDE.md", "2.1.0", "2.0.0"), "CLAUDE.md:2")
expect("an old roadmap", swap("vignettes/articles/roadmap.Rmd", "2.1.0", "2.0.0"), "roadmap.Rmd:1")
expect("an old roadmap that says one release", swap("vignettes/articles/roadmap.Rmd", "two releases ahead, at 2.1.0", "one release ahead, at 2.0.0"),
       "roadmap.Rmd:1")
expect("a medfit version that the code does not name", swap("vignettes/a.Rmd", ">= 0.8.0", ">= 0.7.0"), "asks for medfit 0.7.0")
expect("the same with `or later`", swap("README.md", "medfit 0.9.0 or later", "medfit 0.9.1 or later"), "asks for medfit 0.9.1")
expect("a function that nothing names", swap("NAMESPACE", "export(shown)", "export(shown)\nexport(hidden)"), "hidden() is exported")
expect("a name inside a longer one does not count", swap("README.md", "`shown()`", "`shown_too()` and `x.shown`"), "shown() is exported")
expect("a listed exception that is not exported", swap("NAMESPACE", "export(old_name)\n", ""), "NOT_IN_ARTICLES has old_name")

waiting = {**swap("vignettes/a.Rmd", "CRAN has", "new after 2.0.0, a medfit later than 0.28.0; CRAN has")}
developing = swap("NEWS.md", "# RMediation 2.1.0", "# RMediation (development version)\n\n# RMediation 2.1.0")
expect("wording for unreleased work after the release", waiting, "new after 2.0.0", "later than 0.28.0")
expect("the same in a message of the code", swap("R/a.R", "medfit 0.9.0 or later", "medfit 0.9.0 or later than 0.8.0"), "R/a.R:1")
expect("the same while NEWS has a development version", {**waiting, **developing})
expect("a development version in a release", developing, "NEWS.md:1: still starts", released=True)
expect("a development version in DESCRIPTION", swap("DESCRIPTION", "2.1.0", "2.1.0.9000"), "no release version")
sys.exit(failed)
