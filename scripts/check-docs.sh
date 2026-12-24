#!/bin/bash
# Checks that the English and French docs have the same pages and sections,
# and that every relative link leads to a file.
set -euo pipefail
cd "$(dirname "$0")/.."

python3 - <<'PYTHON'
import re, sys
from pathlib import Path

problems = []
def text(page):
    """The page without its code blocks."""
    return re.sub(r"```.*?```", "", page.read_text(), flags=re.S)
def outline(page):
    return [len(mark) for mark in re.findall(r"^(#+) ", text(page), flags=re.M)]

pages = {language: {p.name for p in Path("docs", language).glob("*.md")} for language in ("en", "fr")}
for name in sorted(pages["en"] ^ pages["fr"]):
    problems.append(f"{name} exists in only one language")
pairs = [(Path("docs/en", name), Path("docs/fr", name)) for name in sorted(pages["en"] & pages["fr"])]
for english, french in pairs + [(Path("README.md"), Path("README.fr.md"))]:
    if outline(english) != outline(french):
        problems.append(f"{english} and {french} don't have the same sections")

documents = [*Path(".").glob("*.md"), *Path("docs").rglob("*.md"), *Path(".github").rglob("*.md")]
for page in documents:
    links = re.findall(r"\]\(([^)\s]+)\)", text(page)) + re.findall(r'(?:src|srcset|href)="([^"]+)"', text(page))
    for link in links:
        target = link.split("#")[0]
        if target and not re.match(r"[a-z]+:", target) and not (page.parent / target).exists():
            problems.append(f"{page}: broken link {link}")

print("\n".join(problems) or f"{len(pairs)} pages match in both languages, and every link leads somewhere.")
sys.exit(bool(problems))
PYTHON
