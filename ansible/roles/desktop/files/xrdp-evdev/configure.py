#!/usr/bin/env python3
"""Set the Workstation-specific paths in the isolated upstream xrdp config."""
from pathlib import Path
import re
import sys

prefix = Path(sys.argv[1])
port = int(sys.argv[2])
if port not in (3389, 3391):
    raise ValueError("Choose the main RDP port or the loopback preview port")

changed = False

def write(path, text):
    global changed
    if not path.exists() or path.read_text() != text:
        path.write_text(text)
        changed = True

def update(path, updates):
    text = path.read_text()
    for section, settings in updates.items():
        pattern = re.compile(rf"(^\[{re.escape(section)}\]\n)(.*?)(?=^\[|\Z)", re.M | re.S)
        def apply(match):
            body = match[2]
            for key, value in settings.items():
                line = f"{key}={value}"
                entry = re.compile(rf"^[ \t]*{re.escape(key)}[ \t]*=.*$", re.M)
                if entry.search(body):
                    body = entry.sub(lambda _: line, body, count=1)
                else:
                    body = line + "\n" + body
            return match[1] + body
        text, count = pattern.subn(apply, text, count=1)
        if count != 1:
            raise ValueError(f"Missing xrdp section {section} in {path}")
    write(path, text)

update(prefix / "etc/xrdp/xrdp.ini", {
    "Globals": {
        "port": f"tcp://127.0.0.1:{port}",
        "name": "Workstation",
        "certificate": "/etc/xrdp/cert.pem",
        "key_file": "/etc/xrdp/key.pem",
        "runtime_user": "xrdp",
        "runtime_group": "xrdp",
    },
    "Logging": {"LogFile": f"{prefix}/var/log/xrdp.log", "EnableSyslog": "false"},
})

sesman = prefix / "etc/xrdp/sesman.ini"
update(sesman, {
    "Globals": {
        "EnableUserWindowManager": "false",
        "DefaultWindowManager": "/etc/X11/Xsession",
        "ReconnectScript": "/bin/true",
    },
    "Security": {
        "AllowRootLogin": "false",
        "XAuthorityInSystemDir": "yes",
        "SessionSockdirGroup": "xrdp",
    },
    "Sessions": {"X11DisplayOffset": "20"},
    "Logging": {"LogFile": f"{prefix}/var/log/xrdp-sesman.log", "EnableSyslog": "false"},
})
xorg_options = [
    "/usr/lib/xorg/Xorg", "-config", "xrdp/workstation-evdev.conf",
    "-noreset", "-nolisten", "tcp", "-logfile", ".xorgxrdp-evdev.%s.log",
]
text, count = re.subn(
    r"^\[Xorg\]\n.*?(?=^\[|\Z)",
    lambda _: "[Xorg]\n" + "".join(f"param={option}\n" for option in xorg_options) + "\n",
    sesman.read_text(), count=1, flags=re.M | re.S,
)
if count != 1:
    raise ValueError("Missing the Xorg configuration in sesman.ini")
write(sesman, text)

upstream_xorg = (prefix / "etc/X11/xrdp/xorg.conf").read_text()
module_paths = (
    'Section "Files"\n'
    f'    ModulePath "{prefix}/lib/xorg/modules"\n'
    '    ModulePath "/usr/lib/xorg/modules"\n'
    'EndSection\n\n'
)
write(Path("/etc/X11/xrdp/workstation-evdev.conf"), module_paths + upstream_xorg)
print("changed" if changed else "unchanged")
