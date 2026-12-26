"""Read-only local check of catalogue links, PDF, embedded viewer and compressed artwork."""
import json
import posixpath
import re
import subprocess
import sys
import zipfile
from pathlib import Path
from urllib.parse import urlsplit, unquote

HERE=Path(__file__).resolve().parent
BASE=HERE.parent
ROOT=BASE.parents[1]
REPO='/takutootaku1217-prog/desert_rats/'
def require(cond, reason):
    if not cond:
        raise ValueError(reason)

subprocess.run([sys.executable,str(HERE/'build.py'),'--check'],check=True)
records=json.loads((BASE/'catalog.json').read_text(encoding='utf8'))['items']
try:
    files=set(subprocess.check_output(['git','-C',str(ROOT),'ls-files','-z'],stderr=subprocess.DEVNULL).decode('utf8').split('\0'))
except (FileNotFoundError,subprocess.CalledProcessError):
    files=set()
if not files:
    files={p.relative_to(ROOT).as_posix() for p in ROOT.rglob('*') if p.is_file()}
files={p for p in files if not p.startswith('PC/Characters/')}
files.update(p.relative_to(ROOT).as_posix() for p in BASE.rglob('*') if p.is_file())
dirs={posixpath.dirname(name) for name in files}
def check(target,doc):
    u=urlsplit(target)
    path=unquote(u.path)
    if u.scheme:
        require(u.scheme=='https' and path.startswith(REPO),target)
        path=path[len(REPO):]
        if u.netloc=='github.com':
            kind,path=path.split('/',1)
            require(kind in ('tree','blob'),target)
        else:
            require(u.netloc=='raw.githubusercontent.com',target)
        require(path.startswith('hakobune-pc/'),target)
        path=path.split('/',1)[1]
    else:
        if not path:return
        path=posixpath.join(doc.parent.relative_to(ROOT).as_posix(),path)
    path=posixpath.normpath(path)
    require(path in files or path in dirs or any(p.startswith(path+'/') for p in files),f'{doc.name} → {target} → {path}')
count=0
docs=list(BASE.rglob('*.md'))
for doc in docs:
    text=doc.read_text(encoding='utf8')
    for target in re.findall(r'\]\(([^()\s]+)\)',text):
        check(target,doc)
        count+=1
for zpath in BASE.rglob('*.zip'):
    with zipfile.ZipFile(zpath) as z:
        require(z.testzip() is None,str(zpath))
        require(len(set(z.namelist()))==len(z.infolist()),'Duplicate members')
        for name in z.namelist():
            require(not (name.startswith(('/','\\')) or '..' in name.split('/') or '\\' in name or ':' in name),name)
for d in ('Atlas','Profiles','Plates'):
    require({f.stem for f in (BASE/d).iterdir() if f.is_file()}=={r['id'] for r in records},d+' contents')
for page in (BASE/'Cover.jpg',*(BASE/'Plates').glob('*.jpg'),*(BASE/'Cards').glob('*.jpg')):
    raw=page.read_bytes()
    require(raw.startswith(b'\xff\xd8') and raw.endswith(b'\xff\xd9'),str(page))
print('Markdown:',len(docs),'documents,',count,'file and directory links resolved')
import fitz
with fitz.open(BASE/'Book.pdf') as pdf:
    links=0
    destinations=set()
    require(len(pdf)==len(pdf.get_toc()),'Bookmark count')
    names=[item[1] for item in pdf.get_toc()]
    for r in records:
        require(r['name'] in names,r['name'])
    for p in pdf:
        require(p.rect.width>0 and p.get_text().strip(),p.number)
        for hit in p.get_links():
            links+=1
            if hit['kind']==fitz.LINK_URI:
                check(hit['uri'],BASE/'Book.pdf')
            else:
                require(hit['kind']==fitz.LINK_GOTO and 0<=hit['page']<len(pdf),str(hit))
                destinations.add(hit['page'])
    require(destinations==set(range(len(pdf))),'Unreachable pages')
    print('PDF:',len(pdf),'pages,',links,'resolved destinations')
