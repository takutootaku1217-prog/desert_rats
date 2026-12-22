"""Hash RGBA pixels, independent of PNG compression. Pass the root containing
Field, Shadows, Masters and Frames, or a split.gd output directory.
"""
import argparse,hashlib
from pathlib import Path
from PIL import Image

def signatures(root):
    rows=[]
    for area in ["Field","Shadows","Masters","Frames"]:
        for path in sorted((root/area/"aogami").glob("*.png")):
            with Image.open(path) as img:
                assert img.mode=="RGBA" and img.size[0]==img.size[1],path.name
                digest=hashlib.sha256(img.tobytes()).hexdigest()
                rows.append(f"{digest}  {img.width:4d}  {path.relative_to(root).as_posix()}")
    if len(rows)!=1760:
        raise SystemExit(f"Expected 1760 RGBA8 cells. Got {len(rows)}.")
    return "\n".join(rows)+"\n"

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("root",type=Path)
    ap.add_argument("--create",type=Path,help="Make a NEW manifest for a new design")
    args=ap.parse_args()
    text=signatures(args.root)
    if args.create:
        with args.create.open("x",encoding="ascii",newline="\n") as fp:
            fp.write(text)
        print("Created",args.create)
    else:
        check=Path(__file__).resolve().parent.parent/"Checks/pixels.sha256"
        expected=check.read_text(encoding="ascii")
        if expected!=text:
            for a,b in zip(expected.splitlines(),text.splitlines()):
                if a!=b:
                    print("Expected",a,"\nObserved",b)
                    break
            raise SystemExit("Different pixels or frame labels.")
        print("All 1760 cells match the model render, including alpha.")
