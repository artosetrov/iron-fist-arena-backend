#!/usr/bin/env python3
"""Every page, route and server action of the admin asks who is calling.

The check in the layout is for the frame around the page. The page checks for
itself, as the Next.js guide to authentication asks.

    python3 scripts/check_admin_guards.py
"""

import re
import sys
from pathlib import Path

ADMIN = Path(__file__).resolve().parent.parent / "admin" / "src"
# Each of these ends the call for a stranger or gives null for him. The last one
# hands the caller's own token to the backend, which checks it.
GUARDS = {"requireAdmin", "getAdminUser", "requireConfigModifier", "requireStrictAdmin", "callBackendAdminJson"}
# Where one signs in and out.
OPEN = {"app/api/auth/login/route.ts", "app/api/auth/logout/route.ts", "app/api/auth/site/route.ts"}

FUNCTION = re.compile(r"^(export (?:default )?)?(?:async )?function (\w+)", re.M)


def functions(text):
    """(name, is exported, text up to the next one) of every top-level function in a file."""
    found = list(FUNCTION.finditer(text))
    for one, after in zip(found, [*found[1:], None]):
        yield one.group(2), bool(one.group(1)), text[one.end() : after.start() if after else len(text)]


def calls(body, names):
    return any(re.search(rf"\b{name}(?:<[^(]*>)?\(", body) for name in names)


def unguarded(path):
    parts = list(functions(path.read_text(encoding="utf-8")))
    if path.name == "page.tsx":
        # Looking at who it is is not enough: the page has to turn a stranger away.
        return [
            name
            for name, is_exported, body in parts
            if is_exported
            and not calls(body, {"requireAdmin"})
            and not (calls(body, {"getAdminUser"}) and calls(body, {"redirect"}))
        ]
    guards, known = set(GUARDS), 0
    # A file may keep guards of its own, each standing on another.
    while len(guards) != known:
        known = len(guards)
        guards |= {name for name, is_exported, body in parts if not is_exported and calls(body, guards)}
    return [name for name, is_exported, body in parts if is_exported and not calls(body, guards)]


def main():
    files = [
        *ADMIN.glob("app/(dashboard)/**/page.tsx"),
        *ADMIN.glob("app/api/**/route.ts"),
        *ADMIN.glob("actions/*.ts"),
    ]
    if len(files) < 50:
        sys.exit(f"Only {len(files)} admin files found: have the folders moved?")

    bad = []
    for path in sorted(files):
        name = path.relative_to(ADMIN).as_posix()
        if name in OPEN:
            continue
        bad += [f"  admin/src/{name}: {function}" for function in unguarded(path)]
    if bad:
        print("These answer without asking who is calling. Start them with `await requireAdmin()`:")
        print("\n".join(bad))
        sys.exit(1)
    print(f"OK: {len(files)} admin files, each asks who is calling.")


if __name__ == "__main__":
    main()
