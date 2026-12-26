"""Read-only source audit for the stage II shape key file. Blender 4.3.
blender -b Ink.blend --disable-autoexec --python-exit-code 1 -P verify_source.py -- CHECK.json
"""
import bmesh
import bpy
import numpy as np
import hashlib
import datetime
from math import degrees, asin, atan2
from pathlib import Path
import sys
import json


def verify():
    scene = bpy.context.scene
    output = Path(sys.argv[sys.argv.index("--") + 1])
    if output.exists():
        raise FileExistsError(output)
    source = Path(bpy.data.filepath)
    objs = sorted((o for o in scene.objects if "bank" in o), key=lambda o: (o["bank"], o["strand"]))
    assert [(o['bank'], o['strand']) for o in objs] == [(a,b) for a in range(6) for b in range(4)]
    cameras = {}
    for i, key in enumerate("N NE E SE S SW W NW".split()):
        obj = scene.objects["31 · " + key]
        sun = obj.matrix_world.to_3x3().col[2].normalized()
        incline = degrees(asin(sun.z))
        azimuth = (-degrees(atan2(sun.x, sun.y))) % 360
        err = (azimuth - i*45 + 180.) % 360. - 180.
        assert obj.data.type == 'ORTHO' and abs(incline - 34.37) < .01
        assert abs(obj.data.ortho_scale - 896/2.35)<1.e-3 and abs(err) < .002
        cameras[key] = dict(elevation=round(incline,5),ortho_scale=round(obj.data.ortho_scale,5),
                            index_deg=i*45, measured_deg=round(azimuth,4)%360)
    assert not bpy.data.libraries and scene.frame_start == 1 and scene.frame_end == 25
    lines = []
    for o in objs:
        data=o.data
        assert not o.modifiers and not data.shape_keys.use_relative
        assert [k.name for k in data.shape_keys.key_blocks] == ["Flow · %02d" % n for n in range(25)]
        assert all(data.attributes.get("flow_"+v) for v in ("arc","cos_phi","sin_phi","along","width"))
        bm=bmesh.new()
        bm.from_mesh(data)
        opens=sum(int(not e.is_manifold) for e in bm.edges)
        orientation=sum(int(not e.is_contiguous) for e in bm.edges)
        lines.append(dict(name=o.name, bank=o["bank"], strand=o["strand"], vertices=len(bm.verts),
                          triangles=len(bm.faces), boundary=opens, flipped_edge=orientation,
                          max_displacement=0., max_key_error=0.))
        assert all(len(f.verts)==3 for f in bm.faces)
        assert not opens and len(bm.verts) - len(bm.edges) + len(bm.faces)==2, (o.name,opens)
        bm.free()
    stores={}
    pose_count=0
    for frame in range(25):
        scene.frame_set(frame+1)
        deps=bpy.context.evaluated_depsgraph_get()
        for j,o in enumerate(objs):
            expected=np.empty((len(o.data.vertices),3),dtype=np.float32)
            actual=np.empty_like(expected)
            key=o.data.shape_keys.key_blocks[frame]
            key.data.foreach_get('co',expected.reshape(-1))
            o.evaluated_get(deps).data.vertices.foreach_get('co',actual.reshape(-1))
            if not frame:
                stores[j]=actual.copy()
            assert np.all(np.isfinite(actual))
            err=float(np.max(np.abs(actual-expected)))
            delta=float(np.max(np.linalg.norm(actual-stores[j],axis=1)))
            lines[j]["max_displacement"]=max(float(lines[j]["max_displacement"]),round(delta,6))
            lines[j]["max_key_error"]=max(float(lines[j]["max_key_error"]),round(err,7))
            assert err < .003, (o.name, frame,err)
            pose_count+=1
    assert all(d["max_displacement"]>1 for d in lines)
    summary=dict(utc=datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
                 file=source.name,sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                 version=bpy.app.version_string,evaluated=pose_count,
                 meshes=len(lines),vertices=sum(d["vertices"] for d in lines),
                 faces=sum(d["triangles"] for d in lines), cameras=cameras, parts=lines)
    with output.open('x') as f:
        f.write(json.dumps(summary,indent=2,ensure_ascii=False)+"\n")
    print("31 VERIFIED",len(cameras),len(lines),pose_count,summary['vertices'],summary['faces'])


if __name__=="__main__":
    verify()
