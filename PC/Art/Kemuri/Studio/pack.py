"""Package complete, open WebP sheets. Run only against your own NEW output tree."""
import argparse,sys,os,json,zipfile,math,subprocess,shutil,struct
from pathlib import Path

codes=('N','NE','E','SE','S','SW','W','NW')
types=[('map',96,92),('art',448,94),('dot',160,95),('way',80,96)]
def region(src,idx,d):
    # Numerical bounds of the inverted ground density. One-texel padding.
    alpha=(src/('%03d-%02d.map'%(idx,d))).read_bytes()[3::4]
    hits=[i for i,v in enumerate(alpha) if v<255]
    if not hits:return [0.5,0.70,0.5,0.70]
    xs=[i%96 for i in hits]
    return [(min(xs)-1)/96,(hits[0]//96-1)/96,(max(xs)+2)/96,(hits[-1]//96+2)/96]

def manifest(evaluated,log,src,allow_partial=False):
    data=json.loads((evaluated/'clips.json').read_text())
    records={s[0]:list(map(float,s[1:])) for s in (r.split() for r in log.read_text().splitlines()) if len(s)==25}
    clips={'pose':[1,1,False],**data['clips']}
    result={'id':31,'dirs':codes,'anchor':[.5,628/896],'density':2.35/896,'shadow':1.42,'clips':{}}
    audit=[]
    for key,(count,duration,loop) in clips.items():
        poses=[r for r in data['states'] if r['clip']==key]
        s=poses[0]['id']
        if allow_partial and ('%03d-07'%(s+count-1)) not in records:continue
        grid=[min(8,max(1,count//4)),4 if count>1 else 1]
        assert math.prod(grid)==count
        z=dict(grid=grid,first=s,n=count,period=duration,loop=loop,keys=[],eyes=[[] for _ in codes],rect=[[] for _ in codes])
        for q in poses:
            f=q['id']
            z['keys'].append([round(q[i],5) for i in ['lift','trail','squeeze','dart','surge','scatter']])
            for d,word in enumerate(codes):
                line=records['%03d-%02d'%(f,d)]
                anchors=[]
                for offset in (3,11):
                    a,b,x,y,r,alpha,coverage,dark=line[offset:offset+8]
                    anchors.extend(round(num,5) for num in (a,b,x,y,r,alpha))
                    if alpha>.6:assert coverage>=150,(key,f,d,coverage)
                z['eyes'][d].append(anchors)
                small=[max(0,min(448,v+int(k>=2)))/448 for k,v in enumerate(line[19:23])]
                if small[0]>small[2]:small=[.50,.50,.50,.50]
                z['rect'][d].append([round(a,4) for a in small+region(src,f,d)])
                assert line[0]>2,('edge',key,d,f,line[0])
                audit.append([key,word,q['index'],*line[:3],int(line[9]),int(line[17]),*map(int,line[19:23]),line[8],line[16]])
        result['clips'][key]=z
    return result,audit

def exact_write(z,path,b):
    item=zipfile.ZipInfo(path,(2026,12,23,0,0,0))
    item.external_attr=(0o100644<<16)
    item.compress_type=zipfile.ZIP_STORED
    z.writestr(item,b)
def sheets(blocks,src,tmp,dst,meta):
    tmp.mkdir(exist_ok=True,parents=True)
    dst.mkdir(exist_ok=True,parents=True)
    queue=[]
    for action,row in meta['clips'].items():
        for d,word in enumerate(codes):
            for tag,edge,q in types:
                entry=f'{action}-{word}.{tag}'
                if not (tmp/(entry+'.webp')).exists():
                    queue.append(f"{entry} {row['first']} {row['n']} {d} {row['grid'][0]} {q}\n")
    if queue:
        subprocess.run([blocks,src,tmp],text=True,input=''.join(queue),check=True)
    for tag,edge,q in types:
        with zipfile.ZipFile(dst/f'{tag}.zip','w') as z:
            for action,row in meta['clips'].items():
                for word in codes:
                    nm=f'{action}-{word}.{tag}.webp'
                    exact_write(z,nm,(tmp/nm).read_bytes())
    (dst/'Book.json').write_text(json.dumps(meta,separators=(',',':'))+'\n')
def reference(old:Path,dst:Path):
    # Copy complete compressed native frames verbatim. This section is optional.
    directory=old/'dunes'
    if not (directory/'Styles/B/Native.dunes').exists():raise FileNotFoundError(directory)
    b=bytearray(b'MINAMOSW')
    for j in range(4):
        src=directory/('aogami/Native.dunes' if j==3 else 'Styles/B/Native.dunes')
        with src.open('rb') as f:
            assert f.read(8)==b'DUNE2D01'
            count=struct.unpack('<I',f.read(4))[0]
            assert count==(520 if j==3 else 1560)
            entries=f.read(8*count)
            # All idle frames at the same viewing angle, SW.
            first=(j%3)*520+5*65+1
            for ix in range(first,first+16):
                pos,size=struct.unpack_from('<II',entries,8*ix)
                f.seek(pos);raw=f.read(size)
                assert len(raw)==size
                b+=struct.pack('<I',size)+raw
    (dst/'Comparison.bin').write_bytes(b)
    for name in ['Jade.webp','grove.webp']:
        shutil.copyfile(directory/'field'/name,dst/name)
    shutil.copyfile(directory/'aogami/FontLicense.txt',dst/'FontLicense.txt')
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('evaluated',type=Path);ap.add_argument('log',type=Path)
    ap.add_argument('blocks',type=Path);ap.add_argument('raw',type=Path)
    ap.add_argument('temporary',type=Path);ap.add_argument('art',type=Path)
    ap.add_argument('--old',type=Path);ap.add_argument('--partial',action='store_true')
    arg=ap.parse_args()
    data,rows=manifest(arg.evaluated,arg.log,arg.raw,arg.partial)
    sheets(arg.blocks.resolve(),arg.raw,arg.temporary,arg.art,data)
    if arg.old:reference(arg.old,arg.art)
    with (arg.temporary/'Frames.tsv').open('w') as f:
        f.write('clip\tdir\tindex\tmargin\tcoverage\tred\tcore_at_eye0\tcore_at_eye1\tx0\ty0\tx1\ty1\teye0_visibility\teye1_visibility\n')
        for r in rows:f.write('\t'.join(map(str,r))+'\n')
    print(len(rows),'frames:',', '.join(data['clips']))
    print({x.stem:x.stat().st_size for x in arg.art.glob('*.zip')})
if __name__=='__main__':main()
