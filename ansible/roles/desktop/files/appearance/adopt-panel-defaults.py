"""Replace Cinnamon's automatically saved stock layout for the desktop user."""

from pathlib import Path
from xml.etree import ElementTree

from gi.repository import Gio, GLib


def main():
    settings = Gio.Settings.new("org.cinnamon")
    key = "enabled-applets"
    saved = settings.get_user_value(key)
    if (
        saved is None
        or not settings.is_writable(key)
        or settings.get_strv("panels-enabled") != ["1:0:bottom"]
    ):
        return

    # Cinnamon adds instance IDs to the packaged layout on the first login and saves it.
    schema = Path("/usr/share/glib-2.0/schemas/org.cinnamon.gschema.xml")
    stock = ElementTree.parse(schema).findtext(f"./schema[@id='org.cinnamon']/key[@name='{key}']/default")
    stock_layout = GLib.Variant.parse(GLib.VariantType.new("as"), stock, None, None).unpack()
    saved_entries = [entry.rsplit(":", 1) for entry in saved.unpack()]
    if [entry[0] for entry in saved_entries] != stock_layout:
        return

    # Keep IDs so grouped-window pins and other settings follow their applets.
    instance_ids = {entry.rsplit(":", 1)[1]: instance_id for entry, instance_id in saved_entries}
    defaults = settings.get_default_value(key).unpack()
    layout = []
    for default in defaults:
        position, _, _ = default.rpartition(":")
        applet = position.rsplit(":", 1)[-1]
        if applet not in instance_ids:
            return
        layout.append(f"{position}:{instance_ids[applet]}")

    if layout == defaults:
        settings.reset(key)
    elif not settings.set_strv(key, layout):
        raise RuntimeError("Cinnamon did not accept the panel layout")
    Gio.Settings.sync()
    print("changed")


if __name__ == "__main__":
    main()
