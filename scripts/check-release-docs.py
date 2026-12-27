#!/usr/bin/env python3
"""Find stale version statements in the documents, and exported functions that no article mentions.

Usage: python3 scripts/check-release-docs.py [--root DIR] [--released]

Checks, against `Version:` in DESCRIPTION:
  1. the first numbered heading in NEWS.md, `version:` in CITATION.cff, the version in the README heading "From GitHub",
     and "latest GitHub release is X" in CLAUDE.md and AGENTS.md;
  2. every install command for this package that names a tag (`@vX.Y.Z`, `ref = "vX.Y.Z"`); the README has both;
  3. "GitHub is N releases ahead, at X" in the roadmap;
  4. wording for unreleased work, such as "new after 1.12.2" or "a medfit later than 0.28.0". It is right while NEWS.md
     starts with "(development version)" and stale once it does not;
  5. each medfit version that a document asks for is one that DESCRIPTION or the code in R/ names, and the first one after
     `"nde"` in a paragraph is the one in the error message of ci();
  6. every exported function is in an article, a vignette or the README, or in NOT_IN_ARTICLES with a reason.
--released also fails when NEWS.md still starts with "(development version)"; scripts/release.sh uses it.

It reads words, so it cannot tell whether a text is right or complete. Exit status: 0 nothing found, 1 something found
(one line each, file:line), 2 a file that it needs is missing. Standard library only. Test: scripts/test_release_docs.py
"""
import argparse
import re
import sys
from pathlib import Path

NOT_IN_ARTICLES = {
    "ProductNormal2": "a subclass of ProductNormal that users get from ProductNormal()",
    "p_prod3": "superseded by pprodnormal3()",
}
VERSION = r"\d+\.\d+\.\d+"
PINS = {
    "pak": re.compile(r"rmediation@v([\w.-]*\w)", re.I),
    "remotes": re.compile(r"rmediation\"\s*,\s*ref\s*=\s*\"v([\w.-]*\w)", re.I),
}
UNRELEASED = re.compile(rf"\b(?:new|added|changed|fixed)\s+after\s+{VERSION}|\(after\s+{VERSION}\)|\blater\s+than\s+{VERSION}", re.I)
MEDFIT = re.compile(rf"\bmedfit`?\s*(?:\(\s*)?(?:>=\s*)?({VERSION})(?=(?:`|\))?(?P<later>\s+or\s+later)?)", re.I)


def read(path):
    return path.read_text(encoding="utf-8")


def find(root, released=False):
    """The problems, each as `file:line: text`."""
    out = []

    def bad(path, text, position, message):
        line = text.count("\n", 0, position) + 1
        out.append(f"{path.relative_to(root)}:{line}: {message}")

    description = read(root / "DESCRIPTION")
    found = re.search(rf"^Version:\s*({VERSION})\s*$", description, re.M)
    if not found:
        return ["DESCRIPTION:1: no release version (x.y.z) in `Version:`"]
    version = found[1]

    news = read(root / "NEWS.md")
    developing = re.match(r"\s*# RMediation \(development version\)", news) is not None
    if developing and released:
        out.append('NEWS.md:1: still starts with "(development version)"')

    def must_equal(path, pattern, what, every=False):
        text = read(path)
        hits = list(re.finditer(pattern, text, re.M | re.I))
        if not hits:
            out.append(f"{path.relative_to(root)}:1: {what} not found; correct it, or the pattern in this script")
        for hit in hits if every else hits[:1]:
            if hit[1] != version:
                bad(path, text, hit.start(1), f"{what} is {hit[1]}, DESCRIPTION has {version}")

    must_equal(root / "NEWS.md", rf"^# RMediation ({VERSION})", "the newest release heading")
    must_equal(root / "CITATION.cff", rf"^version:\s*\"?({VERSION})", "version")
    must_equal(root / "README.md", rf"^### From GitHub \(release ({VERSION})\)", "the release in the heading")
    for name in ("CLAUDE.md", "AGENTS.md"):
        if (root / name).exists():
            must_equal(root / name, rf"latest\s+GitHub release is ({VERSION})", "the latest release")
    roadmap = root / "vignettes/articles/roadmap.Rmd"
    if roadmap.exists():
        must_equal(roadmap, rf"releases? ahead, at ({VERSION})", "the release that GitHub is at")

    code = description + "".join(read(p) for p in sorted((root / "R").glob("*.R")))
    nde = re.search(rf"it needs medfit ({VERSION}) or later", code)
    known = set(re.findall(rf"medfit\W{{1,6}}(?:>=\s*)?\W{{0,3}}({VERSION})", code))
    # The history in NEWS.md and "What changed" stays as it was.
    articles = sorted(p for p in (root / "vignettes").rglob("*.Rmd"))
    readers = [root / "README.md", *articles]
    for path in readers:
        text = read(path)
        for tool, pattern in PINS.items():
            hits = list(pattern.finditer(text))
            if not hits and path.name == "README.md":
                out.append(f"README.md:1: no {tool} command that installs v{version}")
            for hit in hits:
                if hit[1] != version:
                    bad(path, text, hit.start(), f"installs v{hit[1]}, DESCRIPTION has {version}")
        seen = 0
        for hit in MEDFIT.finditer(text):
            if not (hit["later"] or ">=" in hit[0]):
                continue
            about = text[seen:hit.start()].rsplit("\n\n", 1)[-1]  # the paragraph, from the requirement before this one
            seen = hit.end()
            if hit[1] not in known:
                bad(path, text, hit.start(), f"asks for medfit {hit[1]}, which neither DESCRIPTION nor R/ names")
            elif nde and hit[1] != nde[1] and '"nde"' in about:
                bad(path, text, hit.start(), f"asks for medfit {hit[1]} for \"nde\", and ci() for {nde[1]}")
    if not developing:
        for path in [*readers, *sorted((root / "R").glob("*.R"))]:
            text = read(path)
            for hit in UNRELEASED.finditer(text):
                bad(path, text, hit.start(), f'"{hit[0]}" is wording for unreleased work, and NEWS.md has no development version')

    everything = "\n".join(read(p) for p in readers)
    exports = re.findall(r"^export\(\"?([\w.]+)\"?\)", read(root / "NAMESPACE"), re.M)
    for name in exports:
        named = re.search(rf"(?<![\w.]){re.escape(name)}(?![\w.])", everything)
        if not named and name not in NOT_IN_ARTICLES:
            out.append(f"NAMESPACE:1: {name}() is exported, but no article, vignette or README names it")
    for name in sorted(set(NOT_IN_ARTICLES) - set(exports)):
        out.append(f"scripts/check-release-docs.py:1: NOT_IN_ARTICLES has {name}, which is not exported")
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--released", action="store_true", help="NEWS.md must not start with a development version")
    args = parser.parse_args()
    try:
        problems = find(args.root.resolve(), args.released)
    except OSError as err:
        print(f"check-release-docs: cannot read {err.filename}: {err.strerror}", file=sys.stderr)
        return 2
    print("\n".join(problems) if problems else "check-release-docs: nothing stale found")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
