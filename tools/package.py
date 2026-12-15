"""Validate and build a DOSPKG from a metadata file with inline UTF-8 payloads."""
import hashlib
import json
import re
import sys
from pathlib import Path

def seal(pkg):
    raw = bytearray()
    size = 0
    assert re.fullmatch(r"[a-z][a-z0-9-]*", pkg["Package"])
    assert re.fullmatch(r"\d{1,4}\.\d{1,4}\.\d{1,4}", pkg["Version"])
    assert pkg["Architecture"] == "cc"
    for path, s in sorted(pkg["Files"].items()):
        assert re.fullmatch(r"/(usr/bin|usr/share|etc/opt)/[\w-][\w.-]*", path, re.ASCII)
        data = s.encode()
        assert len(data) <= 32768
        size += len(data)
        raw += path.encode() + b"\0" + str(len(data)).encode() + b"\0" + data
    assert (1 <= len(pkg["Files"]) <= 64 or (pkg.get("Meta") and pkg["Depends"])) and size <= 65536
    return {**pkg, "Installed-Size": size, "SHA256": hashlib.sha256(raw).hexdigest()}

if __name__ == "__main__":
    source = json.loads(Path(sys.argv[1]).read_text())
    Path(sys.argv[2]).write_text(json.dumps(seal(source), indent=2) + "\n")
