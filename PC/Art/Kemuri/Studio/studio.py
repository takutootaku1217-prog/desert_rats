"""In Blender 4.3.2: --background --factory-startup --python studio.py -- DEST
or load the editable blend first and add --read. The evaluated meshes, rather
than a screen-space drawing, are exported for the external cel pass.
"""
import sys,os,json,struct
from pathlib import Path
import numpy as np
import bpy
from math import pi,cos,sin,radians
from mathutils import Vector
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import motion, shape
args=sys.argv[sys.argv.index('--')+1:]
dest=Path(args[0]).resolve()
dest.mkdir(exist_ok=True,parents=True)
sc=bpy.context.scene
obs=bpy.data.objects
states=list(motion.actions())

def material(name,col):
    m=bpy.data.materials.new(name)
    m.diffuse_color=tuple((int(col[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1.,)
    m.roughness=.92
    return m

def camera(deg,name):
    # Horizontal right, ground away, vertical world height. One unit on screen
    # is 2.35 of the previous 896 px drawing coordinates.
    a=radians(180-deg)
    h=Vector((sin(a),cos(a),0))
    eye=-h*shape.H+Vector((0,0,shape.K))
    local_up=h*shape.K+Vector((0,0,shape.H))
    cam=bpy.data.cameras.new(name)
    cam.type='ORTHO'
    cam.ortho_scale=896/shape.SCALE
    cam.clip_start=.05
    cam.clip_end=3000
    ob=bpy.data.objects.new(name,cam)
    sc.collection.objects.link(ob)
    ob.location=local_up*((628.-448)/shape.SCALE)+eye*710
    ob.rotation_euler=(-eye).to_track_quat('-Z','Y').to_euler()
    ob.hide_set(True)
    return ob

def run():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.preferences.filepaths.save_version=0
    sc['character']='Kemuriuro.31'
    sc['basis_angle']=34.3721279
    sc.render.resolution_x=sc.render.resolution_y=896
    sc.render.resolution_percentage=100
    sc.render.fps=24
    sc.render.film_transparent=True
    sc.frame_start=1
    sc.frame_end=len(states)
    sc.camera=camera(225,'CAM · SW · 34.37')
    for i,label in enumerate(('N','NE','E','SE','S','SW','W','NW')):
        if i!=5:camera(i*45,'CAM · '+label)
    bpy.ops.object.light_add(type='SUN',location=(-260,-190,460))
    sun=bpy.context.object
    sun.name='Light · preview · SW'
    sun.rotation_euler=Vector((.77,.14,-1.)).to_track_quat('-Z','Y').to_euler()
    sun.data.energy=2.8
    sun.hide_set(True)
    sc.world.color=(.055,.033,.074)
    palette=[material(n,c) for n,c in zip(['Heart','Shadow mist','Mulberry','Wisteria','Silk','Gold'],['311837','59305f','944b85','c473b0','e08cbf','ffc52a'])]
    groups=[bpy.data.collections.new(q) for q in ['01 Heart','02 Streams','03 Wisps','04 Eyes']]
    for group in groups:sc.collection.children.link(group)
    for idx,(name,mat,xyz,attr,seed) in enumerate(shape.build()):
        r,c,_=xyz.shape
        p=xyz.reshape(-1,3)
        faces=[]
        for i in range(r-1):
            for j in range(c):
                a=i*c+j;b=i*c+(j+1)%c
                faces.append([a,b,b+c,a+c])
        faces.append(list(range(c-1,-1,-1)))
        faces.append(list(range((r-1)*c,r*c)))
        if mat!=0:faces=[face[::-1] for face in faces]
        me=bpy.data.meshes.new(name)
        me.from_pydata(p.tolist(),[],faces)
        me.update()
        me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),dtype=np.bool_))
        ob=obs.new(name,me)
        groups[0 if mat==0 else (2 if mat==4 else 1)].objects.link(ob)
        me.materials.append(palette[mat])
        ob['smoke_id']=idx
        ob['family']=mat
        ob['phase']=seed
        for j,label in enumerate(['arc','cos_phi','sin_phi','along','width']):
            aa=me.attributes.new('v_'+label,'FLOAT','POINT')
            aa.data.foreach_set('value',attr[:,:,j].astype('f').ravel())
        ob.shape_key_add(name='Rest')
        modes=motion.mode(xyz,attr,name,mat,seed)
        for k,label in enumerate(motion.NAMES):
            if np.max(np.abs(modes[k]))<.0001:continue
            key=ob.shape_key_add(name=label)
            key.data.foreach_set('co',(p+modes[k]).astype('f').ravel())
            key.slider_min=-4
            key.slider_max=4
            anim=me.shape_keys.animation_data_create()
            if not anim.action:anim.action=bpy.data.actions.new('Flow · '+name)
            curve=anim.action.fcurves.new(data_path=key.path_from_id('value'))
            curve.keyframe_points.add(count=len(states))
            vals=np.array([(fr,values[k]) for fr,cn,n,t,values,s,q in states],dtype='f')
            curve.keyframe_points.foreach_set('co',vals.ravel())
            for keypt in curve.keyframe_points:keypt.interpolation='LINEAR'
            curve.update()
    for sigma in (-1,1):
        loc=np.array([sigma*17.35,-90.5,109.0])
        d=motion.mode(loc.reshape(1,1,3),np.zeros((1,1,5)),'Heart',0,1.3)[:,0,:]
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=tuple(loc))
        ob=bpy.context.object
        for collection in list(ob.users_collection):collection.objects.unlink(ob)
        groups[3].objects.link(ob)
        ob.name='Eye.L' if sigma<0 else 'Eye.R'
        ob.data.materials.append(palette[5])
        ob.rotation_euler=(radians(-24),radians(-sigma*32),radians(sigma*18))
        for fr,cn,n,t,vals,squint,visible in states:
            ob.location=loc+np.asarray(vals)@d
            ob.scale=Vector((10.65,4.15,5.85*max(.06,1.-squint)))*max(.001,visible)
            for prop in ['location','scale']:ob.keyframe_insert(data_path=prop,frame=fr)
    for fr,cn,n,t,vals,squint,visible in states:
        if n==0:sc.timeline_markers.new(cn,frame=fr)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=obs['Crown']
    bpy.context.view_layer.objects.active.select_set(True)
    sc.frame_set(1)
    bpy.context.view_layer.update()
    for scr in bpy.data.screens:
        for area in scr.areas:
            if area.type=='VIEW_3D':
                v=area.spaces.active
                v.region_3d.view_perspective='CAMERA'
                v.region_3d.view_camera_zoom=12
                v.overlay.show_overlays=False
                v.clip_end=3600
                v.shading.color_type='MATERIAL'
                v.shading.show_cavity=True
    txt=bpy.data.texts.new('Readme · 31')
    txt.write('Kemuriuro 31   /   Volumetric strokes, orthographic camera\nThe solid view previews the volumes only. Use the Studio renderer for the ink, grain, masks, glow and alpha.\nSelect a volume and edit its Basis or relative shape keys. Keep named vertex attributes intact.\nFrames are samples, not playback time. Use clips.json in Godot.\n')
    for fr,cn,n,*_ in states:
        if n==0:txt.write(f'{fr}    {cn}\n')
    if '--draft' not in args:
        bpy.ops.wm.save_as_mainfile(filepath=str(dest/'Kemuriuro.blend'),compress=True)
if '--read' not in args:run()
assert sc.get('character')=='Kemuriuro.31'
objects=sorted([ob for ob in sc.objects if 'smoke_id' in ob],key=lambda ob:ob['smoke_id'])
samples=[]
for fr,cn,j,t,v,s,f in states:
    if '--draft' in args and fr!=1:break
    sc.frame_set(fr)
    bpy.context.view_layer.update()
    dep=bpy.context.evaluated_depsgraph_get()
    pts=[];tris=[];offset=0
    for ob in objects:
        evaluated=ob.evaluated_get(dep)
        mesh=evaluated.data
        N=len(mesh.vertices)
        xyz=np.empty(3*N,dtype='<f4')
        mesh.vertices.foreach_get('co',xyz)
        mat=np.asarray(evaluated.matrix_world,dtype='f')
        xyz=xyz.reshape(N,3)@mat[:3,:3].T+mat[:3,3]
        if fr==1:
            mesh.calc_loop_triangles()
            ids=np.empty(3*len(mesh.loop_triangles),dtype=np.int32)
            mesh.loop_triangles.foreach_get("vertices",ids)
            tris.append(ids.reshape(-1,3)+offset)
            vals=np.empty((8,N),dtype='<f4')
            for n,label in enumerate(['arc','cos_phi','sin_phi','along','width']):
                mesh.attributes['v_'+label].data.foreach_get('value',vals[n])
            vals[5]=ob["family"];vals[6]=ob["phase"];vals[7]=ob['smoke_id']
            pts.append(np.c_[xyz,vals.T])
        else:pts.append(xyz)
        offset+=N
    vertices=np.vstack(pts).astype('<f4')
    if fr==1:
        triangles=np.vstack(tris).astype('<u4')
        with open(dest/'cage.bin','wb') as stream:
            stream.write(struct.pack('<2I',len(vertices),len(triangles)))
            vertices.tofile(stream);triangles.tofile(stream)
    else:vertices.tofile(dest/('%03d.bin'%fr))
    eye=obs['Eye.L']
    samples.append(dict(id=fr,clip=cn,index=j,clock=t,eyes=[list(obs[k].matrix_world.translation) for k in ('Eye.L','Eye.R')],aperture=float(eye.scale.z)/5.85,gold=(float(eye.scale.x)/10.65 if f!=0 else 0.0),lift=v[1],trail=v[6],squeeze=v[8],dart=v[9],scatter=v[11],surge=v[10]))
meta=dict(figure=31,objects=len(objects),vertices=len(vertices),triangles=len(triangles),scale=shape.SCALE,camera=[shape.K,shape.H],clips=motion.CLIPS,states=samples)
(dest/'clips.json').write_text(json.dumps(meta,separators=(',',':'))+'\n')
print(f"KE31  {len(objects)} volumes  {len(vertices)} vertices  {len(triangles)} faces  {len(samples)} samples")
