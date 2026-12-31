import hashlib
import json
import pathlib
import re
import struct
import sys

import yaml

bundle, themed, theme_file = map(pathlib.Path, sys.argv[1:])
theme = json.loads(theme_file.read_text())
manifest = json.loads((bundle / "manifest.json").read_text())
assert manifest["schemaVersion"] == 1
assert manifest["profile"] == "cwilliams@personal-pc-win"
assert manifest["retainGenerations"] in range(1, 26)
assert re.fullmatch(r"[a-f0-9]{64}", manifest["identity"])
assert {entry["id"] for entry in manifest["packages"].values()} == {
    "glzr-io.glazewm", "AmN.yasb", "Flow-Launcher.Flow-Launcher", "wez.wezterm",
    "Git.Git", "GitHub.cli", "Obsidian.Obsidian",
}
assert manifest["packages"]["yasb"]["scope"] == "machine"
assert manifest["packages"]["glazewm"]["setupInstallerOptions"] == ["Custom_InstallZebar=0"]
kanata_exe = (bundle / "bootstrap/kanata.exe").read_bytes()
assert hashlib.sha256(kanata_exe).hexdigest() == manifest["kanataX64Sha256"]
pe_offset = struct.unpack_from("<I", kanata_exe, 0x3C)[0]
assert kanata_exe[pe_offset:pe_offset + 4] == b"PE\0\0"
assert struct.unpack_from("<H", kanata_exe, pe_offset + 4)[0] == 0x8664
obsidian = bundle / "bootstrap/obsidian"
assert set(manifest["obsidian"]) == {"Backup.ps1", "BackupLauncher.cs", "Vaults.ps1", "stignore", "syncthing.exe"}
for name, digest in manifest["obsidian"].items():
    assert hashlib.sha256((obsidian / name).read_bytes()).hexdigest() == digest
assert {"/.git", "/.stversions", "/Local Only/"} <= set((obsidian / "stignore").read_text().splitlines())
destinations = set()
for entry in manifest["files"]:
    assert entry.keys() == {"name", "owner", "path", "root", "activation", "payload", "sha256"}
    assert entry["root"] in {"profile", "appdata", "localappdata", "startup", "programs"}
    segments = entry["path"].split("/")
    assert all(
        segment and not segment.endswith((".", " ")) and
        not re.search(r'[<>:"|?*\\\x00-\x1f]', segment)
        for segment in segments
    )
    key = (entry["root"], entry["path"].casefold())
    assert key not in destinations
    destinations.add(key)
    payload = (bundle / entry["payload"]).read_bytes()
    assert hashlib.sha256(payload).hexdigest() == entry["sha256"]
    assert b"/nix/store/" not in payload and b"wsl.localhost" not in payload

glaze = yaml.safe_load((bundle / "files/glazewm").read_text())
assert [item["name"] for item in glaze["workspaces"]] == list(map(str, range(1, 16)))
bindings = {}
for entry in glaze["keybindings"]:
    for key in entry["bindings"]:
        normalized = tuple(sorted(key.lower().split("+")))
        assert normalized not in bindings, key
        bindings[normalized] = entry["commands"]
assert bindings[("lalt", "lwin", "space")] == ["toggle-tiling-direction"]
assert bindings[("lalt", "lwin", "r", "shift")] == ["wm-reload-config"]
assert "glazewm-shortcuts.txt" in bindings[("lalt", "lwin", "oem_question", "shift")][0]
guide = (bundle / "files/glazewm-shortcuts").read_text()
assert "Leader + Space" in guide and "Ctrl + Alt + Shift + G" in guide
assert "Tap Caps Lock three times quickly" in guide
kanata = (bundle / "files/kanata").read_text()
assert "(defvirtualkeys native-caps caps)" in kanata
assert "(on-press press-vkey native-caps) 200 (on-press release-vkey native-caps)" in kanata
shortcut = (bundle / "files/gaming-shortcut").read_bytes()
assert struct.unpack_from("<H", shortcut, 0x40)[0] == 0x0747
assert rb"%LOCALAPPDATA%\system-nix\desktop\windows-toggle-mode.cmd" in shortcut
assert ("programs", "toggle gaming mode.lnk") in destinations

for workspace in range(1, 16):
    assert [f"focus --workspace {workspace}"] in bindings.values()
    assert [f"move --workspace {workspace}"] in bindings.values()
assert not set(bindings).intersection(
    tuple(sorted(("lwin", "lalt", key))) for key in ("b", "d", "k", "m", "r", "t", "up", "down")
)
assert glaze["window_effects"]["focused_window"]["border"]["color"] == "#" + theme["accent"]
assert glaze["window_effects"]["other_windows"]["border"]["color"] == "#" + theme["inactive"]

yasb = yaml.safe_load((bundle / "files/yasb").read_text())
for bar in yasb["bars"].values():
    for row in bar["widgets"].values():
        assert all(widget in yasb["widgets"] for widget in row)
css = (bundle / "files/yasb-style").read_text()
assert f"--foreground: #{theme['foreground']};" in css
assert f"--accent: #{theme['accent']};" in css
assert "var(--base" not in css

terminal = (bundle / "files/wezterm").read_text()
assert f'wezterm.font("{theme["name"]}")' in terminal
assert f'"#{theme["background"]}"' in terminal
assert f'"#{theme["foreground"]}"' in terminal
assert float(re.search(r"config.font_size = ([0-9.]+)", terminal)[1]) == theme["size"]
assert float(re.search(r"config.window_background_opacity = ([0-9.]+)", terminal)[1]) == theme["opacity"]
assert '"wsl.exe"' in terminal
assert '"powershell.exe"' in terminal

mode = json.loads((bundle / "files/desktop-settings").read_text())
assert mode == {"components": ["glazewm", "yasb", "kanata"], "flowLauncher": True, "gaming": True}
assert sum(entry["root"] == "startup" for entry in manifest["files"]) == 1

overridden_glaze = yaml.safe_load((themed / "files/glazewm").read_text())
assert overridden_glaze["window_effects"]["focused_window"]["border"]["color"] == "#123456"
assert "--accent: #123456;" in (themed / "files/yasb-style").read_text()
assert '"#123456"' in (themed / "files/wezterm").read_text()
