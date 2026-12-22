"""Create the HD browser's portable archive. The production PNG masters stay lossless."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_STORED
import sys

def names():
    for idx in range(96):
        for end in [".webp", "_s.png"]:
            yield f"turn_{idx:02}{end}"
    for d in "N NE E SE S SW W NW".split():
        yield f"aogami_{d}.webp"
        yield f"aogami_{d}_s.png"
        for m, n in [("idle",16),("move",16),("act",32)]:
            for k in range(n):
                yield f"{m}_{d}_{k:02}.webp"

if __name__ == "__main__":
    dest=Path(sys.argv[1])
    target=dest/'game/aogami.zip'
    root=dest/'render/B'
    wanted=sorted(names())
    assert len(set(wanted))==720
    with ZipFile(target,"x",ZIP_STORED) as out:
        for name in wanted:
            p=root/("Masters" if name.startswith("aogami_") and name.endswith("_s.png") else "Inspect")/"aogami"/name
            out.writestr(ZipInfo("aogami/"+name),p.read_bytes())
    with ZipFile(target) as z:
        assert z.namelist()==["aogami/"+x for x in wanted]
        assert z.testzip() is None
    print(target,"720 HD previews and shadows verified")
