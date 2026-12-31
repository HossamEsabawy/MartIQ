#!/usr/bin/env python3
"""MartIQ — Windows build pubspec fix.

Run from inside MartIQ/ (e.g. `python windows_pubspec_fix.py` from MartIQ/, or
`python ../windows_pubspec_fix.py` if the script sits at the repo root).

Moves sqflite_common_ffi out of dev_dependencies and adds the sqlite3 hook that
builds SQLCipher instead of plain sqlite. Both asserts are load-bearing: if the
edit does not land, the build still goes green and the app dies at runtime with
`Couldn't resolve native function 'sqlite3_initialize'` (or ships a plaintext DB).
"""
import pathlib
import re
import sys

pub = pathlib.Path("pubspec.yaml")
if not pub.exists():
    sys.exit("windows_pubspec_fix: run me from inside MartIQ/ (pubspec.yaml not found)")

raw = pub.read_text(encoding="utf-8")
s = raw.replace("\r\n", "\n")

if "sqflite_common_ffi: ^2.4.8" not in s:
    s = re.sub(
        r"(?m)^  sqflite_sqlcipher: \^3\.4\.1[ \t]*$",
        "  sqflite_sqlcipher: ^3.4.1\n  sqflite_common_ffi: ^2.4.8",
        s,
        count=1,
    )
    s = re.sub(r"(?m)^  sqflite_common_ffi: \^2\.3\.3[ \t]*\n", "", s, count=1)

if "user_defines" not in s:
    s = s.rstrip() + "\n\nhooks:\n  user_defines:\n    sqlite3:\n      source: sqlcipher4\n"

assert "sqflite_common_ffi: ^2.4.8" in s, "pubspec patch failed: dependency not moved out of dev_dependencies"
assert "source: sqlcipher4" in s, "pubspec patch failed: sqlite3 hook not added"

if s != raw:
    pub.write_text(s, encoding="utf-8")
    print("windows_pubspec_fix: patched")
else:
    print("windows_pubspec_fix: already patched")

print("windows_pubspec_fix: sqflite_common_ffi ^2.4.8 + sqlite3 source sqlcipher4 OK")
