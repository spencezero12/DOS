"""Build reproducible installers, per-file digests and distribution metadata."""
from pathlib import Path
import hashlib
import json
import re
import sys
from package import seal

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
dist.mkdir(exist_ok=True)
version = (root / "VERSION").read_text().strip()
sha = lambda data: hashlib.sha256(data).hexdigest()
manifest = json.loads((root / "manifest.json").read_text())
paths = manifest["files"]
assert paths == sorted(set(paths))
optional = manifest.get("optional", [])
assert not set(paths).intersection(optional)
assert set(paths+optional) == {"VERSION", "startup.lua", "uninstall.lua"} | {
    f.relative_to(root).as_posix() for name in ("src", "repository", "rootfs")
    for f in (root / name).rglob("*") if f.is_file()
}
files = {p: (root / p).read_bytes() for p in paths}
for p, data in files.items():
    assert b"\r" not in data and b"]====]" not in data
    if p.endswith("Packages.json"):
        index = json.loads(data)
        assert index["Channel"] == p.split("/")[1]
        for pkg in index["Packages"]:
            if pkg.get("Source"):
                source = pkg["Source"]
                assert source in optional
                code = (root / source).read_text()
                assert sha(code.encode()) == pkg["CodeHash"]
                assert pkg["Files"] == {}
                pkg = {**pkg, "Files": {"/usr/share/"+pkg["Package"]+".lua": code}}
            assert pkg == seal(pkg)
            if index["Channel"] == "stable":
                (dist / (pkg["Package"]+".dospkg")).write_text(json.dumps(pkg, indent=2)+"\n")
digest = sha(b"".join(k.encode()+b"\0"+sha(v).encode()+b"\n" for k,v in files.items()))
bundle = b"local files={}\n"
for p in paths+optional:
    data=(root/p).read_bytes()
    assert b"]====]" not in data and b"\r" not in data
    bundle += b'files["'+p.encode()+b'"]=[====[\n'+data+b']====]\n'
runner = b'assert(load(files["src/boot/setup.lua"],"@setup","t",_ENV))(files,(...),nil,"'+digest.encode()+b'")\n'
(dist/"dos-offline.lua").write_bytes(bundle+runner)
(dist/"dos-uninstall.lua").write_bytes(files["uninstall.lua"])
(dist/"Packages.json").write_bytes(files["repository/stable/Packages.json"])
online = root/"install.lua"
if online.exists():
    source = online.read_text()
    if len(sys.argv) == 3 and sys.argv[1]=="--pin":
        assert re.fullmatch("[a-f0-9]{40}",sys.argv[2])
        source = re.sub(r'local revision="[a-z0-9]+"', 'local revision="'+sys.argv[2]+'"', source)
        source = re.sub(r'local expected="[a-z0-9]+"', 'local expected="'+digest+'"', source)
        online.write_text(source)
    if 'local expected="'+digest+'"' not in source:
        print("Online pin differs from working tree. Refresh after committing payload changes.")
        if "--check" in sys.argv:
            raise SystemExit(1)
    (dist/"dos-installer.lua").write_text(source)
meta = dict(version=version, digest=digest, files={k:sha((root/k).read_bytes()) for k in paths+optional})
(dist/"manifest.json").write_text(json.dumps(meta,indent=2)+"\n")
if (root/"RELEASE-NOTES.md").exists():
    (dist/"RELEASE-NOTES.md").write_bytes((root/"RELEASE-NOTES.md").read_bytes())
studio = dict(Package="studio", Version="0.1.0", Architecture="cc",
              Description="Graphical SDK example", Maintainer="DOS project",
              License="GPL-3.0", Depends=["dde", "das"], Recommends=[], Conflicts=[],
              Files={"/usr/bin/studio": "#!dos-lua\n"+(root/"sdk/desktop/studio.lua").read_text()})
(dist/"studio.dospkg").write_text(json.dumps(seal(studio), indent=2)+"\n")
names = sorted(f for f in dist.iterdir() if f.is_file() and f.name!="SHA256SUMS" and not f.name.startswith("test"))
(dist/"SHA256SUMS").write_text("".join(sha(f.read_bytes())+"  "+f.name+"\n" for f in names))
estimate=sum(max(500,len(v)) for v in files.values())
print(f"{len(files)} files, {estimate} bytes incl. minimum file charges, offline installer {len(bundle+runner)} bytes")
assert estimate < 220000
for category, cap in [("graphics",32000),("desktop",75000),("audio",30000),("applications",145000)]:
    size=sum((root/p).stat().st_size for p in optional if p.startswith("src/"+category+"/"))
    print(category, size, "bytes")
    assert size <= cap
