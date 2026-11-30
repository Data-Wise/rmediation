# Audit: the medfit pkgdown site, and what RMediation adopts (2026-11-30)

Sources read (read-only): medfit `_pkgdown.yml`, `pkgdown/extra.scss`, `pkgdown/templates/layout-redirect.html`, `README.md` top, `scripts/check-site-links.py`, `.github/workflows/site-links.yaml`, `planning/PROPOSAL-docs-site-reorg-2026-11-22.md`, `planning/PROPOSAL-site-redesign-gap-analysis-2026-11-29.md`. The live site was not fetched.

## What medfit decided, and why

| Decision | Reason (medfit's own audit) | Adopt? |
|---|---|---|
| No Bootswatch theme; keep bslib variables | litera sets `p` in Georgia over `base_font` (Inter): two body fonts (H1) | Yes. RMediation also used `litera` with Inter. |
| Font fallback faces (`size-adjust`, `ascent-override`) for Inter, Montserrat, Fira Code | bslib writes stacks with no fallback; web-font swap caused CLS 0.059 | Yes. RMediation uses the same three fonts, so the measured ratios carry over. Not re-measured here. |
| Reserve space for logo and badges (aspect-ratio, badge height, 2-line badge paragraph) | home CLS 0.236 | Yes, generic rules only. medfit's per-badge mobile widths are tied to its badge set and are dropped. |
| Contrast overrides for navbar, version label, developer role | Lighthouse AA at 4.5:1 | Yes. Values copied; not re-measured on this site. |
| `main { max-width: 72ch }`, line-height 1.6 | readability | Yes. |
| Home page code wraps on phones | install block scrolled sideways (H5) | Yes. |
| Hero band (tagline, "Where to start" button), plain div so GitHub still renders a paragraph and a link | one door (R1); first screen | Yes. |
| Model card grid, plain list in a div so GitHub shows a list | "Pick your model" started on the third screen | Yes, as "Pick your method" (six cards: medci, lavaan, serial, MBCO, SEMFit, sensitivity). |
| "Where to start" article first in the Start menu | no single entry point among 45 articles (G2) | Yes, as `articles/start-here`. Prose and tables only, no evaluated code. |
| Grouped navbar (Start, Models, Cookbook, Guides, Reference, How it works, Project), each page in one menu, at most 7 links per group | menu sprawl (74 links), duplicates | Yes, scaled down: RMediation has 14 articles, so Start, Methods, Cookbook, Guides, Reference, Project (6 left items). "How it works" is a heading inside Guides (one page). |
| Cookbook menu by task with anchors | menu was the only recipe index | Yes, 5 task groups. Anchors checked by the crawler. |
| Articles grouped in the article index | one flat list | Yes: Start here, Methods, Guides, Project. |
| `redirects:` plus `layout-redirect.html` keeping `#fragment` | medfit renamed articles in 0.18.0 | Not needed: no article was renamed or moved. Template not copied. |
| Weekly link crawler `scripts/check-site-links.py` and its fixture test | the 2026-11-29 outage was found by a person (G1) | Script and fixture test copied (stdlib Python, no R). Workflow not added; see open questions. |
| "On this page" maps, breadcrumbs, `description:` on every article, 3-line opener | R2 five-second orientation | Partly: `start-here` has the opener and a description. Other articles untouched. |
| Page-level guards in `tests/` (`governance_problems()`, `model_grid_problems()`, ...) | stop regressions | Not adopted: no R code or test changes in this task. |
| Moving governance sections off the README | README mixed home page and changelog | Not adopted: RMediation's README keeps its sections (install variants, usage, citations); only the top was restructured. |

## What changed in RMediation

- `_pkgdown.yml`: `bootswatch: litera` removed; navbar regrouped; `articles:` index added. No `reference:` change.
- `pkgdown/extra.scss`: new, adapted from medfit (no model-specific rules).
- `vignettes/articles/start-here.Rmd`: new.
- `README.md`: hero band and "Pick your method" grid replace the Overview intro; all other sections unchanged.
- `scripts/check-site-links.py`, `scripts/test-check-site-links.sh`: copied; the docstring URL points at RMediation.
- `vignettes/articles/changes-since-cran.Rmd` already states CRAN 1.6.1 and releases to 1.11.2: left as is.

## Not claimed

CLS, Lighthouse and phone-screen numbers are medfit's. None was measured for RMediation.
