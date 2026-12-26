"""Read the *recorded* F5 window's selector highlights. Does not drive Godot.
From Kemuri2  python Studio/check_play.py Media/Play.mp4 Checks/Evidence/Keys
Python 3 + Pillow, FFmpeg and ffprobe. Applies to this exact 1280x720 UI.
A selected button is evidence of the accepted input, not a pose-quality score.
"""
import argparse, hashlib, json, subprocess
from pathlib import Path
from PIL import Image
from collections import Counter

pages = ['V','T','G','B','L/O/U','F','M']
dirs = 'N NE E SE S SW W NW'.split()
moves = 'idle move brake attack hit vanish form'.split()
zooms = [.5,1.,2.,3.]
sizes = [1,10,30,60]
# Sample the unlettered strip below each upper border in Desk.gd.
rows={'tab':([315,442,553,671,783,883,984],18,pages),
      'action':([115+113*i for i in range(7)],602,moves),
      'direction':([110+90*i for i in range(8)],663,dirs),
      'field':([499+80*i for i in range(4)],84,zooms),
      'group':([493+91*i for i in range(4)],84,sizes),
      'low':([911],84,[True]),
      'site':([826+161*i for i in range(3)],452,['crown','mantle','wake'])}
def token(get,row):
    xs,y,names=rows[row]
    active=[names[i] for i,x in enumerate(xs) if get(x,y)>143]
    return active[0] if len(active)==1 else None
def inspect_png(folder):
    checks=[]
    for i,f in enumerate('w w+d d s+d s s+a a w+a'.split()):
        checks.append((f,dict(tab='F',direction=dirs[i],action='move',field=1.)))
    for i,name in enumerate(moves):
        checks.append(('Action'+str(i+1),dict(tab='G',action=name)))
    for i,f in enumerate('Far Field Near Max'.split()):
        checks.append((f,dict(tab='F',field=zooms[i])))
    reports={}
    for name,expected in checks:
        p=folder/(name+'.png')
        with Image.open(p) as img:
            assert img.size==(1280,720)
            im=img.convert('L')
            got={key:token(lambda x,y:im.getpixel((x,y)),key) for key in expected}
        if expected!=got:raise ValueError((name,expected,got))
        reports[name]=dict(selected=got,sha256=hashlib.sha256(p.read_bytes()).hexdigest())
    assert len(set(x['sha256'] for x in reports.values()))==len(reports)
    return reports
def audit(path):
    data=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0",
        "-show_entries","stream=width,height,avg_frame_rate,duration,nb_frames,pix_fmt,codec_name","-of","json",str(path)]))
    info=data['streams'][0]
    assert [info[x] for x in ('width','height','avg_frame_rate','pix_fmt','codec_name')]==[1280,720,'30/1','yuv420p','h264']
    cmd=['ffmpeg','-nostdin','-v','error','-xerror','-threads','2','-i',str(path),
         '-filter_threads','1','-vf',r'select=not(mod(n\,3)),extractplanes=y',
         '-fps_mode','passthrough','-threads','1','-f','rawvideo','-pix_fmt','gray','-']
    proc=subprocess.Popen(cmd,stdout=subprocess.PIPE)
    i=0;totals=Counter();hand=[];capacity=[];samples=[];langs=[];last=None
    while True:
        a=proc.stdout.read(1280*720)
        if not a:break
        assert len(a)==1280*720
        def get(x,y):return a[y*1280+x]
        page=token(get,'tab')
        label=token(get,'action')
        if page:totals[page]+=1
        if page=='V' and label and i<162 and label not in hand:hand.append(label)
        if page=='M' and token(get,'low'):
            value=token(get,'group')
            if value and value not in capacity:capacity.append(value)
        if page=='B':
            site=token(get,'site')
            if site and site not in langs:langs.append(site)
        if page=='F':
            zoom=token(get,'field')
            if zoom and zoom not in samples:samples.append(zoom)
        i+=1
    assert proc.wait()==0
    assert i==(int(info['nb_frames'])+2)//3
    assert set(totals)==set(pages) and min(totals.values())>=3,totals
    assert hand==moves,hand
    assert capacity==sizes,capacity
    assert sorted(samples)==zooms,samples
    assert langs==['crown','mantle','wake'],langs
    return dict(stream=info,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                sampling='every third decoded presentation frame',sampled=i,views=dict(totals),
                first_pass=hand,sites=langs,field_zooms=samples,light_counts=capacity)
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('movie',type=Path)
    ap.add_argument('keys_folder',type=Path)
    opt=ap.parse_args()
    print(json.dumps(dict(captures=inspect_png(opt.keys_folder),play=audit(opt.movie)),indent=2))
