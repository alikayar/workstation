"""Add the Projects place and Git integration to the current user's Dolphin profile."""
import os
from pathlib import Path
import stat
import subprocess
import tempfile
from xml.dom import minidom

projects = Path.home() / "projects"
projects.mkdir(exist_ok=True)
places = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "user-places.xbel"
places.parent.mkdir(parents=True, exist_ok=True)
doc = minidom.parse(str(places)) if places.exists() else minidom.parseString("<xbel/>")
uri = projects.as_uri()
root = doc.documentElement
if root.tagName != "xbel":
    raise ValueError(f"Unexpected Places format in {places}")
if not any(node.getAttribute("href").rstrip("/") == uri for node in root.getElementsByTagName("bookmark")):
    bookmark = doc.createElement("bookmark")
    bookmark.setAttribute("href", uri)
    title = doc.createElement("title")
    title.appendChild(doc.createTextNode("Projects"))
    bookmark.appendChild(title)
    root.appendChild(bookmark)
    with tempfile.NamedTemporaryFile(dir=places.parent, delete=False) as tmp:
        try:
            tmp.write(doc.toxml(encoding="UTF-8"))
            if places.exists():
                os.fchmod(tmp.fileno(), stat.S_IMODE(places.stat().st_mode))
            tmp.flush()
            os.replace(tmp.name, places)
        finally:
            Path(tmp.name).unlink(missing_ok=True)
    print("Added Projects to Places")

key = ["--file", "dolphinrc", "--group", "VersionControl", "--key", "enabledPlugins"]
enabled = subprocess.check_output(["kreadconfig6", *key], text=True).rstrip("\n")
if "Git" not in enabled.split(","):
    subprocess.run(["kwriteconfig6", *key, ",".join(filter(None, [enabled, "Git"]))], check=True)
    print("Enabled Dolphin Git integration")
