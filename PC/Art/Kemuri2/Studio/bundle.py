#!/usr/bin/env python3
"""Make an unpack-and-import Godot project on any OS. No saves or caches.
From PC/Art/Kemuri2:  python Studio/bundle.py /path/to/new/Godot-31.zip
Optionally supply --player /dir/with/exe-and-licenses to make a player-only
supplement for local use. It is not needed when running the normal source.
"""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_STORED, ZIP_DEFLATED
import argparse, hashlib

ROOT=Path(__file__).resolve().parents[1]
IGNORED={".godot",".DS_Store","__pycache__",".git","Thumbs.db","desktop.ini"}
OPAQUE={".otf",".png",".zip",".webp",".ink"}

def payload():
    for s in ["Play.txt","Measure.cmd","Run.cmd"]:
        yield s,ROOT/s
    for p in sorted((ROOT/"Lab").rglob("*")):
        name=p.relative_to(ROOT)
        if p.is_file() and not IGNORED.intersection(name.parts) and not p.name.endswith((".tmp",".log",".bak","~")):
            assert not p.is_symlink(),p
            if p.suffix in [".gd",".gdshader",".gdshaderinc"]:
                assert Path(str(p)+".uid").exists(),p
            yield name.as_posix(),p

def contents(path):
    body=path.read_bytes()
    if path.suffix==".cmd":
        return body.replace(b"\r\n",b"\n").replace(b"\n",b"\r\n")
    if path.name=="Play.txt":
        return b"\xef\xbb\xbf"+body.decode("utf-8-sig").replace("\r\n","\n").replace("\n","\r\n").encode()
    return body

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("out",type=Path)
    ap.add_argument("--player",type=Path,help="Optional additional ZIP of exported EXE, license and third-party notices")
    args=ap.parse_args()
    args.out.parent.mkdir(exist_ok=True,parents=True)
    if args.player:
        src=[(s,args.player/s) for s in ("KemuriuroFlow.exe","GodotLicenses.txt","Player.txt","FontLicense.txt")]
    else:
        src=list(payload())
        files=dict(src)
        assert all(k in files for k in ("Lab/project.godot","Lab/Current.tscn","Lab/Art/map.zip","Lab/Current/Loom.ink","Lab/Current/F7.ink"))
    for k,p in src:
        assert p.is_file() and p.stat().st_size>0,(k,p)
    assert len(set(k.lower() for k,p in src))==len(src)
    with ZipFile(args.out,"x") as b:
        for path,full in src:
            info=ZipInfo("Kemuriuro-31/"+path,(2026,12,23,0,0,0))
            info.create_system=3
            info.external_attr=0o100644<<16
            b.writestr(info,contents(full),compress_type=ZIP_STORED if full.suffix in OPAQUE else ZIP_DEFLATED,compresslevel=9)
    with ZipFile(args.out,"r") as b:
        assert b.testzip() is None
        assert len(b.namelist())==len(src)
        for path,full in src:
            assert b.read("Kemuriuro-31/"+path)==contents(full),path
    print(hashlib.sha256(args.out.read_bytes()).hexdigest(),args.out.name,args.out.stat().st_size,len(src),"files")
if __name__=="__main__":
    main()
