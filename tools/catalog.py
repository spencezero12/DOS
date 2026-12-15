"""Regenerate trusted module metadata without embedding program code in the index."""
import hashlib
import json
from pathlib import Path
from package import seal

spec = json.loads(Path("packages/desktop.json").read_text())
path = Path("repository/stable/Packages.json")
catalog = json.loads(path.read_text())
catalog["Packages"] = [p for p in catalog["Packages"] if p["Package"] not in spec]
extras = set()
for name, (module, desc, deps) in spec.items():
    pkg = dict(Package=name, Version="0.2.0", Architecture="cc", Description=desc,
               Maintainer="DOS project", License="GPL-3.0", Depends=deps,
               Recommends=[], Conflicts=[], Files={})
    if module:
        source = "src/"+module+".lua"
        extras.add(source)
        s = Path(source).read_text()
        pkg["Files"]["/usr/share/"+name+".lua"] = s
        pkg["Source"] = source
        pkg["CodeHash"] = hashlib.sha256(s.encode()).hexdigest()
    else:
        pkg["Meta"] = True
    entry = seal(pkg)
    entry["Files"] = {}
    catalog["Packages"].append(entry)
path.write_text(json.dumps(catalog, indent=2)+"\n")
base = sorted(({"VERSION","startup.lua","uninstall.lua"} | {f.as_posix()
    for folder in ("src","rootfs","repository") for f in Path(folder).rglob("*") if f.is_file()})-extras)
Path("manifest.json").write_text(json.dumps(dict(format=1, files=base, optional=sorted(extras)),indent=2)+"\n")
