import sys,json
from pathlib import Path
def path_records(meta):
    data=meta['states']
    for i,u in enumerate(data):
        idx=i+1
        if u['clip']=='pose':
            idx=i
        else:
            n,period,loop=meta['clips'][u['clip']]
            if u['index']+1==n:idx=i+1-n if loop else i
        v=data[idx]
        delta=[sum((v['eyes'][j][k]-u['eyes'][j][k])*.5 for j in (0,1)) for k in range(3)]
        yield (u['id'],v['id'],u['scatter'],*delta)
if __name__=='__main__':
    for q in path_records(json.loads((Path(sys.argv[1])/'clips.json').read_text())):print(*q)
