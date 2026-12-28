"""make_plugin.py <folder>: a live folder plugin of a person's own as a ZIP (tides.zip), its next version, which reads one more
site (tides-2.zip), and a file that is none (broken.zip)."""
import json
import pathlib
import sys
import zipfile

to = pathlib.Path(sys.argv[1])
to.mkdir(parents=True, exist_ok=True)
manifest = {"id": "test.tides", "name": "Tides", "version": "1.0.0", "apiVersion": 1, "entry": "main.js", "sessionOrigins": ["https://tides.test"]}
script = """
return {
  describe() { return {folderTitle: "Tides", menuTitle: "Tides", icon: "icon.svg", defaultRefreshInterval: 900, refreshIntervals: [900], filters: [], optionGroups: [], statusMessages: {}}; },
  refresh() { return {items: []}; },
};
"""
icon = '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path d="M1 8h14"/></svg>'
later = {**manifest, "version": "1.1.0", "sessionOrigins": ["https://tides.test", "https://moon.test"]}
for zipped, says in {"tides.zip": manifest, "tides-2.zip": later}.items():
    with zipfile.ZipFile(to / zipped, "w", zipfile.ZIP_DEFLATED) as out:
        for name, text in {"manifest.json": json.dumps(says), "main.js": script, "icon.svg": icon}.items():
            out.writestr(f"tides/{name}", text)
(to / "broken.zip").write_bytes(b"not a plugin at all, whatever it is called")
