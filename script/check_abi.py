#!/usr/bin/env python3
"""Verify the compiled ABI still exposes the registry surface we document."""

from __future__ import annotations

import json
import sys
from pathlib import Path

REQUIRED_FUNCTIONS = {
    "set": ["bytes32"],
    "get": ["bytes32"],
    "setByLabel": ["string"],
    "getByLabel": ["string"],
    "setMany": ["bytes32[]"],
    "getMany": ["bytes32[]"],
    "entryOf": ["bytes32"],
    "has": ["bytes32"],
    "nextValue": ["bytes32"],
    "keyCount": [],
    "MAX_VALUE": [],
}

REQUIRED_ERRORS = {
    "NotAdmin",
    "NotWriter",
    "ZeroKey",
    "CounterOverflow",
    "BatchTooLarge",
    "EmptyBatch",
}

REQUIRED_EVENTS = {"CounterSet", "WriterChanged", "AdminChanged"}


def load(path: Path) -> list[dict]:
    with path.open(encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, list):
        raise SystemExit(f"{path} does not contain an ABI array")
    return data


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: check_abi.py <abi.json>", file=sys.stderr)
        return 2

    entries = load(Path(argv[1]))
    functions = {e["name"]: e for e in entries if e.get("type") == "function"}
    errors = {e["name"] for e in entries if e.get("type") == "error"}
    events = {e["name"] for e in entries if e.get("type") == "event"}

    problems: list[str] = []
    for name, expected in REQUIRED_FUNCTIONS.items():
        entry = functions.get(name)
        if entry is None:
            problems.append(f"missing function {name}")
            continue
        actual = [item["type"] for item in entry.get("inputs", [])]
        if actual != expected:
            problems.append(f"{name} inputs {actual} != {expected}")

    for name in sorted(REQUIRED_ERRORS - errors):
        problems.append(f"missing error {name}")
    for name in sorted(REQUIRED_EVENTS - events):
        problems.append(f"missing event {name}")

    if problems:
        for problem in problems:
            print(problem, file=sys.stderr)
        return 1

    print(f"abi ok: {len(functions)} functions, {len(errors)} errors, {len(events)} events")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
