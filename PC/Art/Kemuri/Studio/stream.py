"""Generate numeric renderer input from the Blender pose manifest."""
import sys, json
from pathlib import Path
def items(meta,states=None,directions=range(8),spin=False):
    poses=meta["states"]
    for q in poses:
        idx=q["id"]
        if states and idx not in states:continue
        for d in directions:
            yield (idx, d*(3.75 if spin else 45.), q["clock"], q["scatter"], q["aperture"], q["gold"], *q["eyes"][0], *q["eyes"][1])
def stream(*args,**kwargs):
    return ''.join(' '.join(map(str,x))+'\n' for x in items(*args,**kwargs))
if __name__=='__main__':
    meta=json.loads((Path(sys.argv[1])/'clips.json').read_text())
    spin='--spin' in sys.argv
    states=([1] if spin else [int(n) for n in sys.argv[2].split(',')] if len(sys.argv)>2 and sys.argv[2]!='all' else None)
    angles=(range(96) if spin else [int(n) for n in sys.argv[3].split(',')] if len(sys.argv)>3 and sys.argv[3]!='all' else range(8))
    sys.stdout.write(stream(meta,states,angles,spin))
