"""Build a relocatable Windows Shell Link (MS-SHLLINK)."""

import pathlib
import struct
import sys
import uuid

target = r"%LOCALAPPDATA%\system-nix\desktop\windows-toggle-mode.cmd"
link_clsid = uuid.UUID("00021401-0000-0000-C000-000000000046")
has_environment_target = 1 << 9
prefer_environment_target = 1 << 25
flags = has_environment_target | prefer_environment_target
shift_control_alt = 0x07
hotkey = (shift_control_alt << 8) | ord("G")

# Zero timestamps and omit the local link target so the same file works
# across Windows accounts and produces the same hash on every build.
header = struct.pack(
    "<I16sIIQQQIiIHHII",
    0x4C, link_clsid.bytes_le, flags, 0, 0, 0, 0, 0, 0, 1, hotkey, 0, 0, 0,
)
environment = struct.pack(
    "<II260s520s",
    0x314, 0xA0000001, target.encode("ascii"), target.encode("utf-16le"),
)
terminal = struct.pack("<I", 0)
pathlib.Path(sys.argv[1]).write_bytes(header + environment + terminal)
