"""Editable closed surfaces. Blender 4.3. No add-ons, external paths or drivers.
The file is an authoring tool. Loops, dissolution and the ink style are
finished by Kiln and Godot, not rendered from the Workbench view.
"""
import bpy, math, os, sys, json
from mathutils import Vector
from pathlib import Path
import numpy as np
import shape

def group(label, parent):
    c=bpy.data.collections.new(label)
    parent.children.link(c)
    return c

def material(label,c,alpha=1.):
    mat=bpy.data.materials.new(label)
    mat.diffuse_color=tuple((int(c[k:k+2],16)/255)**2.2 for k in (0,2,4))+(alpha,)
    mat.roughness=.96
    return mat

def camera(deg,name,scene,holder):
    angle=math.radians(180-deg)
    h=Vector((math.sin(angle),math.cos(angle),0))
    eye=-h*shape.H+Vector((0,0,shape.K))
    up=h*shape.K+Vector((0,0,shape.H))
    cam=bpy.data.cameras.new(name)
    cam.type='ORTHO'
    cam.ortho_scale=896/shape.SCALE
    cam.clip_start=.05;cam.clip_end=3000
    o=bpy.data.objects.new(name,cam)
    holder.objects.link(o)
    o.location=up*((628.-448.)/shape.SCALE)+eye*710.
    o.rotation_euler=(-eye).to_track_quat('-Z','Y').to_euler()
    o.hide_set(True)
    return o

def build(name,c,points,indices,mat):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(points.tolist(),[],indices.tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=np.bool_))
    obj=bpy.data.objects.new(name,mesh)
    c.objects.link(obj)
    mesh.materials.append(mat)
    return obj

def shape_key(i):
    return 'Flow · %02d'%i

def lookup(names,fn):
    poses={}
    for obj in bpy.data.objects:
        if 'bank' not in obj:continue
        k=int(obj['bank']);j=int(obj['strand'])
        name='%s · %02d'%(names[k],j+1)
        if (k,j) in poses:
            raise ValueError('Duplicate flow bank '+name)
        coords=fn(k,j,.0)[0]
        if len(obj.data.vertices)!=len(coords) or not obj.data.shape_keys:
            raise ValueError('Keep the vertex order, count and shape keys of '+name)
        if obj.modifiers:
            raise ValueError('This transport reads the named key coordinates only. Apply shape edits to '+name)
        poses[k,j]=obj
    if len(poses)!=24:raise ValueError('Expected 24 original closed volumes. Found '+str(len(poses)))
    def read(k,j,i,base):
        item=poses[k,j]
        pts=np.empty(base.shape,dtype=np.float32)
        key=item.data.shape_keys.key_blocks.get(shape_key(i))
        if not key:raise ValueError('Missing '+item.name+' key '+str(i))
        key.data.foreach_get('co',pts.reshape(-1))
        mat=np.array(item.matrix_world,dtype=np.float64)
        if not np.allclose(mat,np.eye(4),atol=1.e-7):
            pts=pts @ mat[:3,:3].T + mat[:3,3]
        if not np.isfinite(pts).all():raise ValueError('Non-finite position')
        return pts
    return read

def scene(dest,stroke,streams,names,count):
    dest=Path(dest).resolve()
    if dest.exists() or dest.suffix!='.blend':raise ValueError('New .blend destination required')
    dest.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='31 · Currents · Shape keys'
    sc['figure']=31
    sc['altitude']=math.degrees(math.asin(shape.K))
    sc.render.fps=24
    sc.render.resolution_x=sc.render.resolution_y=896
    sc.render.resolution_percentage=100
    sc.render.film_transparent=True
    sc.frame_start=1;sc.frame_end=count
    sc.world=bpy.data.worlds.new('Plum sky')
    sc.world.color=(.059,.029,.059)
    lenses=group('08   |   Lens · 34.37°',sc.collection)
    for i,label in enumerate('N NE E SE S SW W NW'.split()):
        cam=camera(i*45,'31 · '+label,sc,lenses)
        if i==5:sc.camera=cam
    for i,n in ((1,'Origin'),(6,'Swell'),(11,'Turn'),(16,'Extend'),(20,'Peel'),(25,'Release')):
        sc.timeline_markers.new(n,frame=i)
    root=group('07   |   39efde5 · fit only',sc.collection)
    # Quiet, neutral reference from the same 3D stroke recipe.
    # Kept out of the bake so no old silhouette can be overwritten.
    stone=material('Fit · ash','5a3c69')
    heart=material('Fit · core','29112e')
    sun=material('Fit · gaze','ffb825')
    for n,m,xyz,attr,phase in shape.build():
        if m==4:continue
        r,c,_=xyz.shape
        seq=np.arange((r-1)*c)
        other=seq+(1-(seq%c==c-1)*c)
        obj=build('Guide · '+n,root,xyz.reshape(-1,3),np.c_[seq,other,other+c,seq+c],stone if m else heart)
        obj.hide_select=True
    for sign in (-1,1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=(sign*17.35,-90.5,109.0))
        obj=bpy.context.object
        for coll in list(obj.users_collection):coll.objects.unlink(obj)
        root.objects.link(obj)
        obj.name='Guide · Eye '+('L' if sign<0 else 'R')
        obj.data.materials.append(sun)
        obj.scale=(4.8,4.6,11.4)
        obj.rotation_euler=(math.radians(-24),math.radians(-sign*32),math.radians(sign*18))
        obj.hide_select=True
    root.hide_render=True
    inks=[material('Vol · '+n,c) for n,c in zip(
        ['Shadow A','Fold A','Brush A','Shadow B','Fold B','Brush B'],
        ['91467f','c574ac','ec91c3','784790','af67ab','d789cf'])]
    total=0
    chosen=None
    for k,label in enumerate(names):
        holder=group('%02d   |   %s'%(k+1,label),sc.collection)
        for j,recipe in enumerate(streams[k]):
            xyz,attr,indices,_,_=stroke(k,j,.0)
            obj=build('%s · %02d'%(label,j+1),holder,xyz,indices,inks[recipe[0]-2+3*(k%2)])
            obj['bank']=k;obj['strand']=j
            obj['family']=recipe[0];obj['seed']=recipe[1]
            obj['role']=['core','underfold','ridge','fringe'][j]
            mesh=obj.data
            total+=len(mesh.vertices)
            if not chosen:chosen=obj
            for idx,name in enumerate(['arc','cos_phi','sin_phi','along','width']):
                a=mesh.attributes.new('flow_'+name,'FLOAT','POINT')
                a.data.foreach_set('value',attr[:,idx].astype('f').ravel())
            obj.shape_key_add(name=shape_key(0),from_mix=False)
            keys=mesh.shape_keys
            keys.use_relative=False
            for i,t in enumerate(np.linspace(0,1,count)):
                if i==0:continue
                pts=stroke(k,j,t)[0]
                block=obj.shape_key_add(name=shape_key(i),from_mix=False)
                block.data.foreach_set('co',pts.astype('f').ravel())
                block.interpolation='KEY_LINEAR'
            keys.key_blocks[0].interpolation='KEY_LINEAR'
            animation=keys.animation_data_create()
            animation.action=bpy.data.actions.new('Sweep · '+obj.name)
            curve=animation.action.fcurves.new(data_path='eval_time')
            curve.keyframe_points.add(count=count)
            curve.keyframe_points.foreach_set('co',np.array([(i+1,q.frame) for i,q in enumerate(keys.key_blocks)],dtype='f').reshape(-1))
            for key in curve.keyframe_points:key.interpolation='LINEAR'
            curve.update()
            obj.active_shape_key_index=15
    light=bpy.data.lights.new('Sun · preview','SUN')
    light.energy=2.8
    ob=bpy.data.objects.new('Sun · preview',light);lenses.objects.link(ob)
    ob.rotation_euler=Vector((.77,.14,-1.)).to_track_quat('-Z','Y').to_euler()
    ob.hide_set(True)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=chosen
    chosen.select_set(True)
    sc.frame_set(16)
    for screen in bpy.data.screens:
        for card in screen.areas:
            if card.type=='VIEW_3D':
                v=card.spaces.active
                v.region_3d.view_perspective='CAMERA'
                v.region_3d.view_camera_zoom=7
                v.overlay.show_overlays=False
                v.clip_end=4000.
                v.shading.color_type='MATERIAL'
                v.shading.show_cavity=True
    notes=bpy.data.texts.new('About · 31')
    notes.write('31 · ケムリウロ / 立体の煙 A と B\n01–06 are real 3D volumes. 07 is an alignment guide only.\n')
    notes.write('The timeline compares equal ages, not the runtime phase offset. Frames 1–25 map to keys Flow · 00 through 24.\n')
    notes.write('Edit the matching absolute shape key at a selected frame. Keep the custom bank and strand attributes, key names, origin and vertex order. Save a new copy. Rebuild using Studio/rebuild.sh with EDITED set to that copy.\n')
    notes.write('Godot adds the stagger, pressure, noise, transported pigment, erasure, coloured light, gaze and shadow. Disable B to inspect A alone.\n')
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)
    print('EDITABLE',len(streams),'banks,',total,'vertices,',count,'samples')
