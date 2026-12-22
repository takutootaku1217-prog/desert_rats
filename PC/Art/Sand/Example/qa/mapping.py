"""Animation channels, forward travel and detached dust triggers read back from Blender.
Use UTF-8 BOM for spreadsheets on Windows. Entries are zero-based unless labelled otherwise."""
import os,json,math,csv
from pathlib import Path
D=['N','NE','E','SE','S','SW','W','NW'];directions=['北','北東','東','南東','南','南西','西','北西']
names=['アオガミオオカミ'];codes=['23']
skills=['風の匂いを追う']
units=['aogami'];actions=['pose','idle','move','act','turn']
labels=['基本姿勢','待機','移動','固有動作','全周鑑賞']
data_dir=Path(os.environ.get('OUT','build'))
game=Path(os.environ.get('GAME','Dunes'))
(game/'Wild').mkdir(exist_ok=True,parents=True)
target=Path('output/Tables');target.mkdir(exist_ok=True,parents=True)
tracks=[]
def table(file,header,body):
    with (target/(file+'.csv')).open('w',encoding='utf-8-sig',newline='') as fp:
        w=csv.writer(fp);w.writerow(header);w.writerows(body)
K=.564565552227082
table('Directions',['index','方位','code','angle_clockwise_deg','advance_screen_x','advance_screen_y','torso_local_x_screen_x','torso_local_x_screen_y'],[[d,directions[d],D[d],d*45,round(math.sin(d*math.pi/4),7),round(-K*math.cos(d*math.pi/4),7),round(-math.cos(d*math.pi/4),7),round(-K*math.sin(d*math.pi/4),7)] for d in range(8)])
cuts=[];dust=[];markers=[]
for i,key in enumerate(units):
    db=json.loads((data_dir/(key+'.json')).read_text())
    u=db['scale'];n=db['field'];frames=db['frames'];step=db['stride']*u
    track=dict(code=key,number=codes[i],name=names[i],skill=skills[i],tile=n,stride=round(step,6),periods=[0.0]+db['periods']+[4.0],dist=[],puffs=[])
    per=[]
    for j,action in enumerate(actions):
        cf=[f for f in frames if f['clip']==action]
        length=96 if j==4 else len(cf)
        first=[1,50,2,18,66][j]
        step_time=track['periods'][j]/length
        travel=[round(f['travel_readback']*u,6) for f in cf]
        track['dist'].append(travel or [0])
        events=[]
        if action in ('move','act'):
            for frame,f in enumerate(cf):
                prev=cf[(frame-1)%length]['feet']
                for name,foot in f['feet'].items():
                    # local contact point of the toe. The game rotates and translates
                    # the impact into ground space once and leaves the dust behind.
                    realTouch=foot['support'] and not prev[name]['support']
                    if realTouch:
                        x,y,z=foot['p']
                        y-=32
                        power=(.32 if action=='move' else .19)
                        tick=[frame,round(x*u,4),round(y*u,4),round(power*(.84 if name.startswith('rear') else 1.),4)]
                        events.append(tick)
                        dust.append([key,action,*tick,name,'step'])
        track['puffs'].append(events)
        cuts.append([codes[i],names[i],key,labels[j] if j!=3 else skills[i],action,length,8 if j<4 else 1,first,first+length-1,track['periods'][j],round(step_time,6),round(step if j==2 else travel[-1] if j==3 else 0,5),'loop' if j in (1,2,4) else 'once'])
        if j in (1,2,3):
            for f,t in zip(cf,travel):
                active=' '.join(n for n,x in f['feet'].items() if x['support'])
                markers.append([key,action,f['cell'],f['frame'],t,round(t*n/896,6),round(f['air']*u,5),round(db['minZ'][f['frame']-1],5),active])
        for d in range(8 if j<4 else 1):
            for fr in range(length):
                lng=(D[d] if j<4 else 'turn');file=key+'_'+lng if j==0 else ('turn_%02d'%fr if j==4 else action+'_'+lng+'_%02d'%fr)
                d1=D[d] if j<4 else ''
                hh=(4,0,4) if j==0 else ((6,fr//24,6) if j==4 else (8,fr//8,8))
                hi=key+('_hd_pose' if j==0 else '_turn_'+str(hh[1]) if j==4 else '_hi_'+action+str(hh[1]))
                low=key+'_dot_'+('pose' if j==0 else action+str(fr//16)) if j<4 else ''
                shade=low.replace('_dot_','_shadow_') if j<4 else key+'_turn_shadow_'+str(fr//24)
                per.append([key,action,d1,fr,first+fr,d*45 if j<4 else fr*3.75,file+'.png',hi+'.png',d//4 if j==0 else (fr%24)//6 if j==4 else d,d%4 if j==0 else fr%6 if j==4 else fr%8,low+'.png' if low else '',0 if j==0 else d if j<4 else '',d if j==0 else fr%16 if j<4 else '',shade+'.png',0 if j==0 else d if j<4 else (fr%24)//6,d if j==0 else fr%16 if j<4 else fr%6])
    table(key+'_Frames',['unit','clip','dir','frame_0','Blender_frame_1','degrees','source_png','high_sheet','hi_row','hi_col','dot_sheet','dot_row','dot_col','shadow_sheet','shade_row','shade_col'],per)
    tracks.append(track)
table('Clips',['no','名前','unit','動き','clip','samples','dir_count','Blender_start','Blender_end','Godot_seconds','seconds_per_cell','forward_896','playback'],cuts)
table('Motion',['unit','clip','cell','Blender_frame_1','forward_896','forward_dot','flight_component','lowest_vertex_z','grounded_paws'],markers)
table('Sand',['unit','clip','frame','offset_local_x','offset_local_y','size','paw','event'],dust)
for f in (game/'Wild/tracks.json',target/'tracks.json'):f.write_text(json.dumps(tracks,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('timings',len(cuts),'footfall events',len(dust),'pose channels',len(markers))
