"""Build just the observation project from a checkout, without copying user data.

Usage: python3 standalone/assemble.py NEW_DIRECTORY
Only the files listed here are read. The original project is never written.
"""
from hashlib import sha256
from pathlib import Path
import argparse

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[3] / "Hakobune"
WOLF = Path("dunes/aogami")
PATHS = [
    WOLF / name for name in (
        "Room.tscn", "room.gd", "room.gd.uid", "book.gd", "book.gd.uid",
        "folio.gd", "folio.gd.uid", "Wild/tracks.json", "aogami.zip",
        "Native.dunes", "Grid.dunes", "FontLicense.txt",
        "Sans.otf", "Sans.otf.import", "Serif.otf", "Serif.otf.import",
    )
]
for name in ("field/Valley.png", "field/grove.webp", "field/Jade.webp", "plates/Sand.png"):
    PATHS.extend([Path("dunes") / name, Path("dunes") / (name + ".import")])


def make(folder):
    # Use an independent directory, so the editor cannot import a nested project.
    if GAME == folder or GAME in folder.parents or folder.exists():
        raise SystemExit("Choose a new directory outside PC/Hakobune.")
    for name in PATHS + [Path("export_presets.cfg")]:
        if not (GAME / name).is_file():
            raise SystemExit(f"Missing {name}. Run from a complete hakobune-pc checkout.")
    preset = (GAME / "export_presets.cfg").read_text(encoding="utf-8")
    # Keep export targets separate from the all-in-one project.
    preset = preset.replace("/Hakobune.exe", "/Aogami.exe")
    preset = preset.replace("/Hakobune.x86_64", "/Aogami.x86_64")
    if any("/Hakobune." in s for s in preset.splitlines() if s.startswith("export_path=")):
        raise SystemExit("Update the standalone export path first.")
    folder.mkdir(parents=True, exist_ok=False)
    for name in PATHS:
        source = (GAME / name).read_bytes()
        target = folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(source)
        if sha256(source).digest() != sha256(target.read_bytes()).digest():
            raise OSError(f"Copy check failed for {name}")
    (folder / "export_presets.cfg").write_bytes(preset.encode("utf-8"))
    (folder / "START.txt").write_bytes((HERE / "START.txt").read_bytes())
    (folder / "project.godot").write_bytes((HERE / "project.cfg").read_bytes())
    print(f"{len(PATHS)} game files verified. Open {folder / 'project.godot'} in Godot 4.7.2.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    make(parser.parse_args().directory.expanduser().resolve())
