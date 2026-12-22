"""Aogami uses the same eight bearings, 65-pose timebase and turn."""
import sys
from pathlib import Path
root=Path(sys.argv[1]);root.mkdir(parents=True,exist_ok=True)
for k in ["aogami"]:
    dest=root/k;dest.mkdir(exist_ok=True,parents=True)
    dirs=['N','NE','E','SE','S','SW','W','NW']
    for target in ['master','preview','idle','move','act','turn','portrait']:
        with (dest/(target+'.txt')).open('w') as out:
            if target=='portrait':
                print(k,0,253,1152,2304,'HML',file=out)
            elif target=='turn':
                for i in range(96):
                    print(f'turn_{i:02}',0,i*3.75,640,1280,'HST',file=out)
            elif target in ['preview','master']:
                for d,name in enumerate(dirs):
                    print(k+'_'+name,0,d*45,'896 1792 HML' if target=='master' else '512 1024 FS',file=out)
            else:
                for frame in range(32 if target=='act' else 16):
                    for d,name in enumerate(dirs):
                        idx={'idle':49,'act':17,'move':1}[target]+frame
                        print(f'{target}_{name}_{frame:02}',idx,d*45,512,1024,'HFS',file=out)
