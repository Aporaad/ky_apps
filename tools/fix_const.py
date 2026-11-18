"""Remove `const` only where a runtime AppColors getter makes it illegal.

Scratch helper for the purchases UI: a `const` expression is invalid when it reads one of the
palette getters (they are not compile-time constants). For every `const` token, the enclosing
constructor call is scanned; if it mentions such a getter, the keyword is dropped.
"""

from __future__ import annotations

import pathlib
import re

GETTERS = (
    "AppColors.primary",
    "AppColors.primaryDark",
    "AppColors.accent",
    "AppColors.background",
    "AppColors.textPrimary",
    "AppColors.textSecondary",
)

ROOT = pathlib.Path("lib/features/purchases/presentation")
CONST = re.compile(r"\bconst\s+")


def enclosing_span(text: str, start: int) -> tuple[int, int] | None:
    open_at = text.find("(", start)
    if open_at == -1:
        return None

    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                return open_at, index

    return None


def fix(path: pathlib.Path) -> int:
    text = path.read_text(encoding="utf-8")
    removed = 0
    cursor = 0

    while True:
        match = CONST.search(text, cursor)
        if match is None:
            break

        span = enclosing_span(text, match.end())
        if span is None:
            cursor = match.end()
            continue

        chunk = text[span[0] : span[1] + 1]
        if any(getter in chunk for getter in GETTERS):
            text = text[: match.start()] + text[match.end() :]
            cursor = match.start()
            removed += 1
        else:
            cursor = match.end()

    if removed:
        path.write_text(text, encoding="utf-8")

    return removed


total = 0

for file in sorted(ROOT.rglob("*.dart")):
    count = fix(file)
    if count:
        total += count
        print(f"{file}: removed {count}")

print(f"total removed: {total}")
