"""Run from the repository root. Python 3.10+ and Lua 5.2 or texlua."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

def run(*args):
    subprocess.run(args, check=True)

lua = os.environ.get("LUA") or shutil.which("lua5.2") or shutil.which("texlua")
assert lua, "Install Lua 5.2 or texlua"
compiler = shutil.which("luac5.2") or shutil.which("texluac")
assert compiler
run(sys.executable, "tools/build.py", "--check")
sources = list(Path("src").rglob("*.lua"))
for path in sources + list(Path("examples").glob("*.lua")) + list(Path("sdk").rglob("*.lua")) + list(Path(".").glob("*.lua")) + list(Path("tests").glob("*.lua")) + list(Path("dist").glob("dos-*.lua")):
    run(compiler, "-p", str(path))
for path in sources:
    text = path.read_text()
    assert not re.search(r"\b(os\.execute|io\.popen|loadstring|os\.run|shell\.execute)\s*\(", text), path
    if path != Path("src/boot/setup.lua"):  # Offline bootstrap can refresh pinned modules before networking starts.
        assert not re.search(r"\bhttp\.(get|post)\s*\(", text), path
    assert not re.search(r"[ \t]+$", text, flags=re.M), path
sha = Path("src/security/sha256.lua").read_text()
verify = Path("install.lua").read_text()
for line in sha[sha.index("local band"):sha.index("local function xor")].splitlines():
    assert line.strip() in verify, "Keep the bootstrap verifier in sync"
manual = subprocess.check_output([lua, "tools/manual.lua"])
assert manual == Path("docs/commands.md").read_bytes(), "Refresh the command manual"
for doc in list(Path(".").glob("*.md")) + list(Path("docs").glob("*.md")):
    for link in re.findall(r"\]\(([^)#]+)\)", doc.read_text()):
        if not link.startswith("https://"):
            assert (doc.parent / link).is_file(), f"{doc} has broken link {link}"
run(sys.executable, "tests/images.py")
for test in ("core", "crypto", "images", "online", "integration", "dpx", "audio", "desktop"):
    run(lua, "tests/"+test+".lua")
run(sys.executable, "tools/build.py", "--check")
print("PASS syntax, static checks, mock suite, distribution and package validation")
