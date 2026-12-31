import hashlib
import json
import pathlib
import sys

manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
bundle = pathlib.Path(sys.argv[2])
for file in manifest["files"]:
    file["sha256"] = hashlib.sha256((bundle / file["payload"]).read_bytes()).hexdigest()
kanata = bundle / "bootstrap/kanata.exe"
if kanata.is_file():
    manifest["kanataX64Sha256"] = hashlib.sha256(kanata.read_bytes()).hexdigest()
obsidian = bundle / "bootstrap/obsidian"
if obsidian.is_dir():
    manifest["obsidian"] = {
        path.name: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(obsidian.iterdir())
    }
identity = {
    "manifest": manifest,
    "scripts": {
        path.name: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(bundle.glob("*.ps1"))
    },
}
manifest["identity"] = hashlib.sha256(json.dumps(identity, sort_keys=True).encode()).hexdigest()
(bundle / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
