"""Finish the field guide and verify every link. Run on press.cjs output."""
import json
import sys
from pathlib import Path

import fitz

if len(sys.argv) != 2:
    raise SystemExit('python linkpdf.py TEMP_RENDER_DIR')
folder = Path(sys.argv[1])
sections = json.loads((folder / 'links.json').read_text(encoding='utf8'))
index = {item['id']: i for i, item in enumerate(sections)}
if len(index) != len(sections):
    raise ValueError('Duplicate section ID')
doc = fitz.open(folder / 'book.pdf')
if len(doc) != len(sections):
    raise ValueError('Unexpected page count')
toc, total = [], 0
for n, item in enumerate(sections):
    page = doc[n]
    for old in page.get_links():
        page.delete_link(old)
    page = doc.reload_page(page)
    toc.append([1 if item['id'].startswith(('index', 'history')) else 2, item['name'], n+1])
    for row in item['links']:
        url = row['href']
        x, y, w, h = (row[k]*.75 for k in ('x', 'y', 'w', 'h'))
        area = fitz.Rect(x, y, x+w, y+h)
        if not page.rect.contains(area) or w < 18 or h < 10:
            raise ValueError((n, url, area))
        if url.startswith('#'):
            data = dict(kind=fitz.LINK_GOTO, page=index[url[1:]], to=fitz.Point(0, 0))
        elif url.startswith(('https://github.com/takutootaku1217-prog/desert_rats/',
                             'https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/')):
            data = dict(kind=fitz.LINK_URI, uri=url)
        else:
            raise ValueError('Unexpected link '+url)
        page.insert_link({'from': area, **data})
        total += 1
doc.set_toc(toc, collapse=0)
doc.set_metadata(dict(title='ハコ舟 ｜ キャラクター図鑑', author='ハコ舟',
                      subject='港の仲間・砂原の三種・森の狼・ケムリウロ・以前の試作',
                      keywords='ハコ舟　キャラクター図鑑　8方向'))
out = folder / 'Book.pdf'
doc.save(out, garbage=4, deflate=True, deflate_fonts=True, deflate_images=True)
doc.close()
with fitz.open(out) as proof:
    if proof.get_toc() != toc:
        raise ValueError('Incorrect bookmarks')
    for n, item in enumerate(sections):
        page = proof[n]
        actual = page.get_links()
        if len(item['links']) != len(actual):
            raise ValueError('Missing links on page '+str(n+1))
        for row in item['links']:
            target = row['href']
            point = fitz.Point((row['x'] + row['w']/2)*.75, (row['y'] + row['h']/2)*.75)
            hits = [a for a in actual if a['from'].contains(point)]
            if len(hits) != 1 or (hits[0].get('page') != index[target[1:]] if target.startswith('#') else hits[0].get('uri') != target):
                raise ValueError((n, target, hits))
        if ''.join(item['name'].split()) not in ''.join(page.get_text().split()):
            raise ValueError('Missing name on page '+str(n+1))
print(len(sections), 'pages and bookmarks,', total, 'links verified,', out.stat().st_size, 'bytes')
