"""Run from Blender in background mode. Exports both an editable .blend and
a neutral binary triangle stream with sampled parent transforms for the ink pass.
"""
from pathlib import Path
import sys,os,math,struct,importlib,json
import bpy,numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import shop as s
from math import cos,sin,tau,pi
from mathutils import Vector as V, Matrix

args=sys.argv[sys.argv.index('--')+1:]
species=args[0]
out=Path(args[1]).resolve()
out.mkdir(exist_ok=True,parents=True)
poses=65
from rig import rig
def build():
    s.start(species)
    maker=importlib.import_module(species)
    maker.build()
    import sculpt;sculpt.attach_marks()
    s.light_cam()
    for name,(ob,p,i) in s.groups.items():
        ob['center']=list(p)
        ob['order']=i
    rig(species,maker)
    if not '--draft' in args:
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(out/(species+'.blend')),compress=True)
if '--from' not in args:build()
scn=bpy.context.scene
assert scn.get('species')==species
scn.frame_set(1)
bpy.context.view_layer.update()
controls=sorted([o for o in scn.objects if 'order' in o],key=lambda x:x['order'])
rest=[o.matrix_world.inverted() for o in controls]
regions=[o for o in scn.objects if o.type=='MESH' and 'finish' in o]
offset=0
vert=[];tri=[];meta=[]
for i,ob in enumerate(regions):
    me=ob.data;me.calc_loop_triangles()
    points=np.empty(3*len(me.vertices),np.float32);me.vertices.foreach_get('co',points)
    points=points.reshape(-1,3)
    verts=np.empty(len(me.loops),np.int32);me.loops.foreach_get('vertex_index',verts)
    nr=np.empty(3*len(me.loops),np.float32);me.corner_normals.foreach_get('vector',nr)
    nr=nr.reshape(-1,3)
    triids=np.empty(3*len(me.loop_triangles),np.int32);me.loop_triangles.foreach_get('loops',triids)
    triids=triids.reshape(-1,3)
    mat=np.array(ob.matrix_world,dtype=np.float32)
    p=points[verts]@mat[:3,:3].T+mat[:3,3];n=nr@np.linalg.inv(mat[:3,:3])
    # Deduplicate shared corners while keeping split normals for sharp edges.
    full=np.concatenate([p,n],axis=1).astype('<f4')
    _,keep,mapping=np.unique(np.ascontiguousarray(full).view('V24').reshape(-1),return_index=True,return_inverse=True)
    vert.append(full[keep]);tri.append(mapping[triids]+offset)
    meta.append((len(keep),len(triids),ob.parent['order'],ob.data.materials[0]['slot']))
    offset+=len(keep)
v=np.concatenate(vert);t=np.concatenate(tri)
assert np.isfinite(v).all() and t.max()<len(v)
frames=[]
chart=json.loads(bpy.data.texts['samples.json'].as_string())
size=scn['scale_to_ink']
v[:,:3]*=size
names=[o.name.split(" | ",1)[1] for o in controls]
assert names[0]=='root'

for i in range(poses):
    scn.frame_set(i+1)
    frames.append(np.stack([np.array(ob.matrix_world@m)[:3,:] for ob,m in zip(controls,rest)]))
    pose=frames[-1]
    shift=pose[0,:2,3].copy()
    chart[i]['travel_readback']=round(float(-shift[1]),5)
    chart[i]['origin_xy']=(-shift*size).tolist()
    pose[:,:2,3]-=shift
    pose[:,:,3]*=size
scn.frame_set(1)
with (out/(species+'.ink3')).open('wb') as f:
    f.write(struct.pack('<6I',8082026,len(controls),len(meta),len(v),len(t),len(frames)))
    for a,d in ((meta,'<u4'),(v,'<f4'),(t,'<u4'),(frames,'<f4')):
        f.write(np.asarray(a,dtype=d).tobytes())
def visibility():
    lo,hi=[],[]
    for j,pose in enumerate(frames):
        q=0;minZ=1e8;maxZ=-1e8
        for count,nt,ctrl,mat in meta:
            z=v[q:q+count,:3]@pose[ctrl,2,:3]+pose[ctrl,2,3]
            minZ=min(minZ,float(z.min()));maxZ=max(maxZ,float(z.max()))
            q+=count
        lo.append(round(minZ,3));hi.append(round(maxZ,3))
    return dict(minZ=lo,maxZ=hi)
stats=dict(species=species,meshes=len(meta),triangles=len(t),nodes=names,parts=[o.name for o in regions],frames=chart,scale=size,field=scn['px_field'],stride=scn['stride'],periods=list(scn['seconds']),vertex_count=len(v),bounds=[v[:,:3].min(0).tolist(),v[:,:3].max(0).tolist()],clips={'rest':[1,1],'move':[2,17],'act':[18,49],'idle':[50,65],'turn':[66,161]},**visibility())
(out/(species+'.json')).write_text(json.dumps(stats,indent=2))
print('ASSEMBLED',species,len(meta),'parts,',len(controls),'controllers,',len(t),'facets',stats['bounds'], min(stats["minZ"]),max(stats["minZ"]))
