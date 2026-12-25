#!/usr/bin/env python3

from __future__ import annotations

import re
import subprocess
import sys
import argparse
import os
from pathlib import Path
from urllib.parse import urlparse

PLACEHOLDER_PREFIXES = (
    "__MISSING_",
    "YOUR_",
    "REPLACE_",
)


def strip_inline_comment(value: str) -> str:
    for index in range(len(value) - 1):
        if value[index:index + 2] != "//":
            continue
        if index == 0 or value[index - 1].isspace():
            return value[:index].rstrip()
    return value.strip()


def normalize_xcconfig_value(value: str) -> str:
    return value.replace(r"\:", ":")


def parse_xcconfig(path: Path, seen: set[Path] | None = None) -> dict[str, str]:
    seen = seen or set()
    resolved_path = path.resolve()
    if resolved_path in seen:
        return {}
    seen.add(resolved_path)

    values: dict[str, str] = {}
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("//"):
            continue
        if line.startswith("#include"):
            match = re.match(r'#include\??\s+"([^"]+)"', line)
            if not match:
                continue
            include_path = path.parent / match.group(1)
            optional = line.startswith("#include?")
            if include_path.exists():
                values.update(parse_xcconfig(include_path, seen))
            elif not optional:
                raise FileNotFoundError(f"Missing required xcconfig include: {include_path}")
            continue
        if "=" not in line:
            continue
        key, raw_value = line.split("=", 1)
        values[key.strip()] = strip_inline_comment(raw_value)
    return values


def resolve_value(key: str, values: dict[str, str], stack: tuple[str, ...] = ()) -> str:
    if key in stack:
        raise ValueError(f"Circular xcconfig reference: {' -> '.join(stack + (key,))}")
    raw_value = values.get(key, "")

    def replace(match: re.Match[str]) -> str:
        nested_key = match.group(1)
        return resolve_value(nested_key, values, stack + (key,))

    resolved = re.sub(r"\$\(([^)]+)\)", replace, raw_value)
    return normalize_xcconfig_value(resolved)


def validate_xcconfig_url_literals(path: Path) -> None:
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("//"):
            continue
        if "=" not in raw_line:
            continue
        _, raw_value = raw_line.split("=", 1)
        value = strip_inline_comment(raw_value)
        if "//" in value:
            fail(
                f"{path.name}:{line_number} uses a literal // sequence. "
                "In xcconfig files build URLs with $(HEXBOUND_URL_SLASH) so Xcode does not truncate them."
            )


def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)


def warn(message: str) -> None:
    print(f"WARNING: {message}", file=sys.stderr)


def validate_required_key(name: str, values: dict[str, str], *, allow_placeholders: bool) -> str:
    value = resolve_value(name, values)
    if not value:
        fail(f"{name} is empty")
    if not allow_placeholders and value.startswith(PLACEHOLDER_PREFIXES):
        fail(f"{name} still uses a placeholder value")
    if not allow_placeholders and "your-" in value.lower():
        fail(f"{name} still uses example text")
    return value


def validate_supabase_key_live(project_url: str, key: str) -> None:
    """Asks Supabase whether the key opens this project.

    Every build up to 1.0.6 (17) carried a key that looked right (an anon JWT
    with this project's ref) and that Supabase refused: no session could be
    refreshed, so signed-in players were logged out on every launch. The shape
    of a key proves nothing; only the project's own answer does.
    """
    try:
        result = subprocess.run(
            ["curl", "-sS", "-o", os.devnull, "-w", "%{http_code}", "-m", "15",
             "-H", f"apikey: {key}", f"{project_url}/auth/v1/settings"],
            capture_output=True, text=True, check=False,
        )
    except OSError as error:
        fail(f"could not run curl to check HEXBOUND_SUPABASE_ANON_KEY: {error}")
    status = result.stdout.strip()
    if status == "200":
        return
    if status in ("401", "403"):
        fail(
            "Supabase refuses HEXBOUND_SUPABASE_ANON_KEY (HTTP " + status + "). "
            "Copy the publishable key from Supabase > Settings > API Keys into Local.secrets.xcconfig."
        )
    fail(f"could not check HEXBOUND_SUPABASE_ANON_KEY (HTTP {status or 'none'}): {result.stderr.strip()}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Hexbound iOS release config.")
    parser.add_argument(
        "--allow-missing-local-values",
        action="store_true",
        help="Validate config structure without requiring real local secrets/URLs.",
    )
    args = parser.parse_args()

    project_root = Path(__file__).resolve().parents[1]
    config_dir = project_root / "Config"

    validate_xcconfig_url_literals(config_dir / "Local.secrets.example.xcconfig")
    local_secrets = config_dir / "Local.secrets.xcconfig"
    if local_secrets.exists():
        validate_xcconfig_url_literals(local_secrets)

    debug_values = parse_xcconfig(config_dir / "Debug.xcconfig")
    release_values = parse_xcconfig(config_dir / "Release.xcconfig")

    allow_placeholders = args.allow_missing_local_values

    debug_env = validate_required_key("HEXBOUND_APP_ENV", debug_values, allow_placeholders=allow_placeholders)
    release_env = validate_required_key("HEXBOUND_APP_ENV", release_values, allow_placeholders=allow_placeholders)
    if debug_env != "staging":
        fail(f"Debug.xcconfig must set HEXBOUND_APP_ENV=staging, got {debug_env!r}")
    if release_env != "production":
        fail(f"Release.xcconfig must set HEXBOUND_APP_ENV=production, got {release_env!r}")

    debug_api = validate_required_key("HEXBOUND_API_BASE_URL", debug_values, allow_placeholders=allow_placeholders)
    release_api = validate_required_key("HEXBOUND_API_BASE_URL", release_values, allow_placeholders=allow_placeholders)
    validate_required_key("HEXBOUND_SUPABASE_PROJECT_URL", release_values, allow_placeholders=allow_placeholders)
    validate_required_key("HEXBOUND_SUPABASE_ANON_KEY", release_values, allow_placeholders=allow_placeholders)
    validate_required_key("HEXBOUND_GOOGLE_CLIENT_ID", release_values, allow_placeholders=allow_placeholders)
    validate_required_key("HEXBOUND_GOOGLE_REVERSED_CLIENT_ID", release_values, allow_placeholders=allow_placeholders)

    if not allow_placeholders and not debug_api.startswith("https://"):
        fail("HEXBOUND_API_BASE_URL for Debug must use https://")
    if not allow_placeholders and not release_api.startswith("https://"):
        fail("HEXBOUND_API_BASE_URL for Release must use https://")

    if not allow_placeholders:
        debug_host = urlparse(debug_api).netloc
        release_host = urlparse(release_api).netloc
        supabase_host = urlparse(
            validate_required_key("HEXBOUND_SUPABASE_PROJECT_URL", release_values, allow_placeholders=False)
        ).netloc
        if not debug_host:
            fail("HEXBOUND_API_BASE_URL for Debug is missing a host")
        if not release_host:
            fail("HEXBOUND_API_BASE_URL for Release is missing a host")
        if not supabase_host:
            fail("HEXBOUND_SUPABASE_PROJECT_URL is missing a host")
        validate_supabase_key_live(
            resolve_value("HEXBOUND_SUPABASE_PROJECT_URL", release_values).rstrip("/"),
            resolve_value("HEXBOUND_SUPABASE_ANON_KEY", release_values),
        )
    if debug_api == release_api:
        warn(
            "Debug and Release API hosts are the same. This keeps local builds working, "
            "but a dedicated staging backend should replace it before team-scale QA."
        )

    print("iOS release config preflight passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
