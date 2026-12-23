"""Audit the distributed 31 lab with the Python 3 standard library.

Run before first import to also check the saved editor project file. Use
--structure if you intentionally changed the assets on your work copy.
No output files are created. A usable copy still needs a Godot playtest.
"""
import csv
import hashlib
import json
from pathlib import Path
import sys
import zipfile

HERE = Path(__file__).resolve().parent
LAB = HERE.parent / 'Lab'
ART = LAB / 'Art'
EDGES = dict(art=448, dot=160, map=96, way=80)
DIRS = 'N NE E SE S SW W NW'.split()
N = dict(pose=1, idle=16, move=16, brake=16, attack=32, hit=16, vanish=24, form=24)


def need(ok, label):
    if not ok:
        raise ValueError(label)


def check_hashes():
    tracked = set()
    for row in (HERE / 'Lab.sha256').read_text().splitlines():
        want, name = row.split('  ', 1)
        path = (HERE.parent / name).resolve()
        need(path.is_relative_to(LAB.resolve()) and path not in tracked, name)
        tracked.add(path)
        with path.open('rb') as f:
            got = hashlib.sha256()
            for block in iter(lambda: f.read(1024*1024), b''):
                got.update(block)
        need(got.hexdigest() == want, 'SHA256 mismatch: '+name)
    print('SHA256 OK:', len(tracked), 'tracked Lab files')


def webp(data):
    need(data[:4] == b'RIFF' and data[8:12] == b'WEBP', 'WebP signature')
    need(int.from_bytes(data[4:8], 'little')+8 == len(data), 'RIFF length')
    tag = data[12:16]
    if tag == b'VP8X':
        return (int.from_bytes(data[24:27], 'little')+1,
                int.from_bytes(data[27:30], 'little')+1,
                bool(data[20] & 16))
    if tag == b'VP8 ':
        need(data[23:26] == b'\x9d\x01\x2a', 'VP8 prefix')
        return (int.from_bytes(data[26:28], 'little') & 16383,
                int.from_bytes(data[28:30], 'little') & 16383, False)
    need(tag == b'VP8L' and data[20] == 47, 'WebP codec')
    a = int.from_bytes(data[21:25], 'little')
    return (a & 16383)+1, ((a >> 14) & 16383)+1, bool(a & (1 << 28))


def inspect():
    conf = (LAB / 'project.godot').read_text('utf8')
    for flag in ['config/custom_user_dir_name="hakobune-31-isolated-lab"',
                 'run/main_scene="res://Observatory.tscn"',
                 'window/size/viewport_width=1280', 'window/size/viewport_height=720']:
        need(flag in conf, flag)
    doc = json.loads((ART / 'Book.json').read_text('utf8'))
    need(doc['id'] == 31 and doc['dirs'] == DIRS and doc['anchor'] == [.5, 628/896], 'view')
    clips = doc['clips']
    need(set(N) == set(clips), 'actions')
    frame = 1
    spans = set()
    for name, n in N.items():
        tab = clips[name]
        need(tab['n'] == n and tab['period'] > 0 and tab['first'] == frame, name)
        need(tab['loop'] == (name in ('idle', 'move')), 'loop '+name)
        cols, rows = tab['grid']
        need(n == cols*rows and len(tab['keys']) == n, 'grid and animation '+name)
        for prop, count in [('eyes', 12), ('rect', 8)]:
            need(len(tab[prop]) == 8, prop)
            for k, direction in enumerate(DIRS):
                data = tab[prop][k]
                need(len(data) == n and all(len(row) == count for row in data), name+' '+prop)
                if prop == 'eyes':
                    need(all(0 <= row[e] <= 1 for row in data for e in [5, 11]), 'eye flags')
                    spans.update((name, direction, t) for t in range(n))
        frame += n
    need((ART / 'Yaw.bin').stat().st_size == 24*24*8*(frame-1), 'rotation map')
    types = json.loads((ART / 'Materials.json').read_text('utf8'))
    need([q['name'] for q in types] == list('煙炎霧水') and
         all(q.keys() == types[0].keys() for q in types), 'material controls')
    for tag, side in EDGES.items():
        with zipfile.ZipFile(ART / (tag+'.zip')) as z:
            need(len(z.infolist()) == 64, tag)
            for name, t in clips.items():
                for direction in DIRS:
                    fn = f'{name}-{direction}.{tag}.webp'
                    w, h, alpha = webp(z.read(fn))  # Full read checks stored CRC too.
                    need([w, h] == [k*side for k in t['grid']], fn)
                    if tag in ('art', 'dot'):
                        need(alpha, 'Missing transparency '+fn)
        print('OK:', tag, '64 sheets,', side, 'px cells')
    for d in DIRS:
        fn = HERE.parent / 'Plates' / (d+'.png')
        with fn.open('rb') as f:
            header = f.read(26)
        need(header[:8] == b'\x89PNG\r\n\x1a\n' and header[25] == 6 and
             all(int.from_bytes(header[i:i+4], 'big') == 896 for i in (16, 20)), d)
    with (HERE / 'Frames.tsv').open(encoding='utf8') as f:
        table = list(csv.DictReader(f, delimiter='\t'))
    need(len(table) == len(spans), 'frame count')
    blank = 0
    for row in table:
        spans.remove((row['clip'], row['dir'], int(row['index'])))
        if float(row['coverage']):
            need(float(row['margin']) > 0, 'edge '+str(row))
        else:
            need(row['clip'] in ('vanish', 'form'), 'blank '+str(row))
            blank += 1
    need(not spans, 'missing frames')
    print('OK:', len(table), 'frame records,', blank, 'empty in vanish/form, 8 RGBA plates')


if __name__ == '__main__':
    if '--structure' not in sys.argv:
        check_hashes()
    inspect()
