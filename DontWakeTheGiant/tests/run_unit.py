#!/usr/bin/env python3
"""Runs tests/unit.luau with the standalone `luau` CLI.

The CLI sandboxes globals per module, so Roblox-style stubs (Color3, Random) would not be
visible inside required modules. This runner inlines each `require("../src/...")` as an
immediately-invoked function so the modules share the test file's stubbed globals.

Usage: python3 tests/run_unit.py [path/to/luau]
"""
import os, re, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
src = open(os.path.join(ROOT, "tests", "unit.luau")).read()

def inline(match):
    rel = match.group(1)
    path = os.path.normpath(os.path.join(ROOT, "tests", rel + ".luau"))
    body = open(path).read()
    body = "\n".join(l for l in body.splitlines() if not l.startswith("--!"))
    return "(function()\n" + body + "\nend)()"

combined = re.sub(r'require\("(\.\./src/[^"]+)"\)', inline, src)
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(combined)
    tmp = f.name
try:
    sys.exit(subprocess.call([luau, tmp]))
finally:
    os.unlink(tmp)
