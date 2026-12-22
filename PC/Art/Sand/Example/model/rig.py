"""Build editable Blender Armature objects and bake command channels onto the bones.
A parent socket on each bone head makes the parts independently replaceable.
"""
from sculpt import *
import motion
def rig(key,maker):
    C=bpy.context
    data=bpy.data.armatures.new(key+' | anatomical controls')
    arm=bpy.data.objects.new('POSE • '+key.title(),data)
    s.coll.objects.link(arm)
    C.view_layer.objects.active=arm
    arm.select_set(True)
    arm.show_in_front=True
    data.display_type='OCTAHEDRAL'
    bpy.ops.object.mode_set(mode='EDIT')
    bones={}
    for name,(o,p,idx) in groups.items():
        bone=data.edit_bones.new(name)
        bone.head=p;bone.tail=p+Y*(24 if name!='root' else 98)
        if o.parent:bone.parent=bones[o.parent.name.split(' | ',1)[1]]
        if name.endswith(' thigh'):bone.tail=groups[name[:-6]+' shin'][1]
        if name.endswith(' shin'):
            bone.tail=groups[name[:-5]+(' hock' if name[:-5]+' hock' in groups else ' paw')][1]
        if name.endswith(' hock'):bone.tail=groups[name[:-5]+' paw'][1]
        if name.endswith(' paw'):bone.tail=p+F*52-Z*p.z*.62
        if name=='body':bone.tail=p+F*112+Z*16
        if name=='skull':bone.tail=p+F*159-Z*54
        if name in ('tail','tail tip'):bone.tail=p+Y*124-Z*32
        if name.startswith('pinna'):bone.tail=p+V((61 if name.endswith('.L') else -61,64,102))
        if name.startswith('mane'):bone.tail=p+V((0,128,108))
        if name.startswith('ruff'):bone.tail=p+V((0,86,-42))
        if name.startswith('gaze'):bone.tail=p+Y*19
        bones[name]=bone
    bpy.ops.object.mode_set(mode='OBJECT')
    orient={}
    tiers={j:data.collections.new(j) for j in ('01 · centre','02 · face & senses','03 · mane & brush','04 · forelimbs','05 · hindlimbs')}
    for name,(o,p,idx) in groups.items():
        b=data.bones[name]
        q=b.matrix_local.to_quaternion().normalized();orient[name]=q
        o.parent=arm;o.parent_type='BONE';o.parent_bone=name
        o.matrix_parent_inverse=Matrix.Identity(4)
        o.location=(0,-b.length,0)
        o.rotation_mode='QUATERNION'
        o.rotation_quaternion=q.inverted()
        o.hide_select=True;o.empty_display_size=1.5
        slot=3 if name.startswith('fore') else 4 if name.startswith('rear') else 0 if name in ('body','root') else 2 if name.startswith(('tail','mane','ruff')) else 1
        list(tiers.values())[slot].assign(b)
        b.color.palette=['THEME09','THEME03','THEME06','THEME04','THEME02'][slot]
    prev={}
    index=[]
    s.scn.render.fps=24
    s.scn.render.resolution_percentage=100
    size=motion.span_units[key]
    cam=s.scn.camera
    a=radians(34.3721279191524)
    origin=V((0,-cos(a),sin(a)))*1900+180/size*V((0,sin(a),cos(a)))
    cam.data.ortho_scale=896/size
    cam.data.clip_start=5
    cam.name='Cam • orthographic 34.37'
    sun=bpy.data.objects['Afternoon']
    sun.rotation_euler=(-V((-.61,.42157,1.))).to_track_quat('-Z','Y').to_euler()
    sun.location=(-610,421,1000)
    s.scn.timeline_markers.clear()
    for mark,f in [('Stand',1),('Locomotion · 16',2),('Signature · 32',18),('Idle · 16',50),('Orbit · 96',66)]:
        s.scn.timeline_markers.new(mark,frame=f)
    whole=[('pose',0)]+[(clip,j) for clip,N in [('move',16),('act',32),('idle',16),('turn',96)] for j in range(N)]
    for f,(clip,j) in enumerate(whole,1):
        p=motion.Pose(key,maker,clip if clip!='turn' else 'pose',j)
        if clip=='turn':
            p.control('root',a=(0,0,pi-tau*j/96))
        if f<=65:
            index.append(dict(frame=f,clip=clip,cell=j,travel=p.travel,air=p.air,feet=p.feet,maxoffset=p.maxoffset))
        if f<=66:
            cam.location=origin+F*p.travel
            cam.keyframe_insert(data_path='location',frame=f,group='Follow ground')
        for name,b in arm.pose.bones.items():
            if f>66 and name!='root':continue
            d,r,scale=p.ops.get(name,(O,Quaternion(),V((1,1,1))))
            q=orient[name];rot=(q.inverted()@r@q).normalized()
            if name in prev and prev[name].dot(rot)<0:rot.negate()
            prev[name]=rot
            b.rotation_mode='QUATERNION'
            b.rotation_quaternion=rot
            b.location=q.inverted()@d
            b.scale=scale
            for ch in ['location','rotation_quaternion','scale']:
                b.keyframe_insert(data_path=ch,frame=f,group=name)
    arm.animation_data.action.name='Performance | '+key.title()
    for ob in [arm,cam]:
        for f in ob.animation_data.action.fcurves:
            for k in f.keyframe_points:k.interpolation='LINEAR'
    scn=s.scn
    scn.frame_start=1;scn.frame_end=161
    scn.frame_set(1)
    scn['species']=key;scn['scale_to_ink']=size;scn['altitude_deg']=34.3721279191524
    scn['px_field']=motion.dot_pixels[key];scn['stride']=motion.stride[key];scn['seconds']=motion.timing[key]
    scn['clips']='01 stand   02–17 move   18–49 signature   50–65 idle   66–161 turntable'
    scn['mount']='Select POSE • '+key.title()+' then Pose Mode. All moving parts follow the armature. Z up, South along -Y.'
    scn['stream']='The camera follows ground translation. The atlas removes only XY travel. Export from this file with --from.'
    text=bpy.data.texts.new('01 | START HERE')
    text.write('ハコ舟 ｜ '+key+'\n\n'+scn['clips']+'\n'+scn['mount']+'\n'+scn['stream']+'\n\n図鑑の斜め絵から補った全周モデル。POSE オブジェクトを選択してポーズモードで編集。ボーンを表示するにはオーバーレイをオン。毎フレームFKにベイク済みです。ソケットの下の各メッシュも編集できます。\n立体の色と輪郭を付けた納品PNGは専用のインク工程で書き出しています。\n')
    text=bpy.data.texts.new('samples.json');text.write(json.dumps(index))
    for bm in bpy.data.materials:bm['slot']=s.palette[bm.name]
    C.view_layer.update()
    for name,(o,p,idx) in groups.items():
        assert (o.matrix_world.translation-p).length<.002,(name,o.matrix_world.translation,p)
    return index
