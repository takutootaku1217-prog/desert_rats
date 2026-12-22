#!/usr/bin/env python3
"""Rebuild selected frames from the original Dunes Cel studio, then compare the B PNGs."""
from argparse import ArgumentParser
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys
from zipfile import ZipFile

SOURCE = "7a5df71a56bf5b23ae14598a4d9d6bd2b5d97fee9da53f256e2e8ced68d3fec2"
ANIMALS = ("togera", "zagra", "haneri")
REFERENCE = Path(__file__).with_name("reference.sha256")


def check(folder):
    items = [line.split("  ", 1) for line in REFERENCE.read_text().splitlines()]
    if len(items) != 72 or len({line[1] for line in items}) != 72:
        raise SystemExit("The reference must contain 72 unique filenames.")
    failed = []
    for digest, name in items:
        file = folder / name
        if not file.is_file() or sha256(file.read_bytes()).hexdigest() != digest:
            failed.append(name)
    if failed:
        raise SystemExit("Missing or changed B PNGs:\n" + "\n".join(failed))
    print("Reference B: 72/72 PNG files match the archived originals.")


def reproduce(source, output):
    if sha256(source.read_bytes()).hexdigest() != SOURCE:
        raise SystemExit("Unexpected studio hash. No code was run.")
    output.mkdir(exist_ok=False, parents=True)
    with ZipFile(source) as package:
        package.extractall(output)
    root = output / "Studio"
    env = dict(os.environ)
    env.setdefault("OMP_NUM_THREADS", "4")
    env.update(OPENBLAS_NUM_THREADS="1", NUMEXPR_NUM_THREADS="1", PYTHONDONTWRITEBYTECODE="1")

    def run(*args, directory=root, **variables):
        subprocess.run(args, cwd=directory, env={**env, **variables}, check=True)

    run("bash", "src/reopen.sh", *ANIMALS, directory=root / "ref", OUT="release", REOPEN="readback")
    run(sys.executable, "rebuild/parts.py", "ref/readback", "maps")
    run(sys.executable, "rebuild/shots.py", "maps")
    run("bash", "rebuild/build.sh", "./draw")
    for key in ANIMALS:
        folder = root / "maps" / key
        lines = (folder / "preview.txt").read_text().splitlines()
        for clip, wanted in (("idle", "idle_N_03"), ("move", "move_E_07"), ("act", "act_SE_21")):
            choices = (folder / (clip + ".txt")).read_text().splitlines()
            lines.append(next(line for line in choices if line.split()[0] == wanted))
        high = (folder / "master.txt").read_text().splitlines()
        hero = [line for line in high if line.split()[0] == key + "_SE"]
        if len(lines) != 11 or len(hero) != 1:
            raise SystemExit("Unexpected shot list for " + key)
        for rays, batch in [(44, lines), (56, hero)]:
            job = folder / f"check{rays}.txt"
            job.write_text("\n".join(batch) + "\n")
            run("./draw", key, "ref/readback", "maps", str(job), "proof", str(rays), "one")
    check(root / "proof/B")


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("studio", type=Path, help="Unchanged Dunes-Cel-Studio.zip")
    cli.add_argument("output", type=Path, help="New, non-existing directory")
    args = cli.parse_args()
    reproduce(args.studio.resolve(), args.output.resolve())
