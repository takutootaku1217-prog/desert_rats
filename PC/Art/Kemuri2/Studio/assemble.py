"""Collect descriptors and directional pages. No generated cache is required for shipping."""
from pathlib import Path
import sys,json,shutil
cache=Path(sys.argv[1]);wind=Path(sys.argv[2]);dest=Path(sys.argv[3])
dest.mkdir(exist_ok=True,parents=True)
metadata={}
for level in 'NF':
    for d in range(8):
        key=level+str(d)
        page=json.loads((cache/(key+'.json')).read_text())
        assert len(page['banks'])==6 and max(page['size'])<=4096
        for l,t,r,b,x,y,sx,sy in page['banks']:
            assert r-l>0 and b-t>0 and sx>0 and sy>0 and x+sx*5<1.000001 and y+sy*5<1.000001
        metadata[key]=page
        shutil.copyfile(cache/(key+'.webp'),dest/(key+'.ink'))
for name in ['Between.png','Courses.png','Sectors.png','Waypoints.json']:
    shutil.copyfile(wind/name,dest/name)
(dest/'Pages.json').write_text(json.dumps(metadata,separators=(',',':'))+'\n')
print(len(metadata),'directional pages,',sum(x.stat().st_size for x in dest.glob("*.ink")),'bytes of pigment')
