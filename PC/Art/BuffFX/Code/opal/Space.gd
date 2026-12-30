extends RefCounted
## Allocate camera-facing lanes by intersecting every scanline of a whole glyph
## trajectory with the expanded silhouette of the body. The body can turn at
## any time. The facing index is deliberately not a parameter to this class.
const Body=preload("res://opal/Footprint.gd")
const S=preload("res://tide/Status.gd")
const FAR=99999.
const NONE=Vector2(FAR,FAR)
const HINGE=Vector2(10.5,-12.5)
const OPAL=Vector2(0,-44.)
var skin
var gap:=0.
var width:=NONE
var profile:Dictionary
var catalogue:Dictionary
var zoom:=1.
var _moves={}
var _traces={}
static var trajectories={}
var crowded:=false
var compressed:=false
var foreground:=false
var fixed_pair:=false
var flank:Dictionary={}
var shaped:=false
var banking:=false
var _forward:Dictionary={}

func reset(body,ppu:float,limits:=NONE,pair:bool=false,walls:Dictionary={})->void:
    ppu=maxf(.12,ppu)
    var air:=ceilf(8.*maxf(2.55,.95+4.51/ppu))*.125
    if skin==body and gap==air and width==limits and fixed_pair==pair and is_same(flank,walls):return
    skin=body
    zoom=ppu
    width=limits
    gap=air
    profile=body.inflate(gap)
    catalogue=Body.shape_catalogue()
    crowded=minf(width.x,width.y)<100.
    compressed=false
    foreground=false
    fixed_pair=pair
    flank=walls
    banking=walls.has("cell")
    shaped=not banking and not walls.is_empty()
    _moves.clear()
    _traces.clear()
    _forward.clear()

func _row(y:int,side:int)->float:
    # Regain the contour at the top of the hood without a snap once a symbol
    # clears the very last occupied scanline.
    var ext:Vector2=profile.get(y,Vector2(-INF,-INF))
    return maxf(skin.widest*.46,ext.x if side<0 else ext.y)

func _range(points:PackedVector3Array,slip:float,k:float,side:int,soft:bool)->Vector2:
    var x0:=-INF
    var xmax:=-INF
    for p in points:
        var y:=p.z*k+slip
        var y0:=floori(y)
        var reach:=_row(y0,side)
        if soft:
            var a:=maxf(reach,_row(y0+1,side))
            var b:=maxf(a,_row(y0+2,side))
            reach=lerpf(maxf(a,_row(y0-1,side)),b,y-y0)
        elif y+k>y0+1.:
            reach=maxf(reach,_row(y0+1,side))
        x0=maxf(x0,reach-p.x*k)
        # In tight formations compare the actual opposite silhouette at this
        # height. A neighbour's hood does not consume its entire ankle corridor.
        var credit:=0.
        if shaped:
            var a:Vector2=flank.get(y0,Vector2.ZERO)
            var b:Vector2=flank.get(y0+1,Vector2.ZERO)
            credit=minf(a.x,b.x) if side<0 else minf(a.y,b.y)
        xmax=maxf(xmax,p.y*k-credit)
    return Vector2(x0,xmax)

## Static lanes use the swept support over every exposure. A moving crystal
## instead reads the two bounding rows at the current fractional height.
func place(key:String,side:int=1,progress:float=0.,paired:bool=false)->Vector3:
    if banking:return _bank(key,side,progress)
    var moving:=key=="crystal"
    var token:=key+str(side)+str(paired)
    if not moving and _moves.has(token):return _moves[token]
    var sheet:PackedVector3Array=catalogue[key]
    var slot:=width.x if side<0 else width.y
    var k:=1.
    var shift:=0.
    if key=="glass":
        shift=clampf(skin.ymin*.226-2.5,-26.,-19.)
    elif key.begins_with("seal"):
        shift=11.8 if paired else .0
    elif moving:
        var v:=clampf(progress,0.,1.)
        var y0:=clampf(skin.ymin*.404,-38.,-27.)
        # Green occupies the shoulder while the blue glass uses the belt.
        if paired:y0=minf(skin.ymin*.87,-79.)
        shift=y0-(23. if paired else 35.)*(v*.54+smoothstep(0.,1.,v)*.46)
    var s:=_range(sheet,shift,1.,side,moving)
    if slot<FAR:
        # Capacity is decided once per whole path, not at the instant a crest passes.
        var budget:=s
        if moving:
            budget=Vector2(maxf(-skin.xmin,skin.xmax)+gap+20.,20.)
        if budget.x+budget.y>slot:
            compressed=true
            var floor_scale:=.48 if key=="glass" else .46 if key=="flare" else .56
            var fits:=true
            # A close formation leaves more space at shin level than at the hood.
            # Choose one trajectory for the whole effect before its first emission.
            var deficit:float=maxf(0.,budget.x+budget.y-slot)
            if moving:
                k=clampf((slot-(skin.widest+gap))/40.,floor_scale,1.)
                if slot<skin.widest+gap+40.*floor_scale and not paired:
                    var close_high:=clampf(.303*skin.ymin,-27.,-18.)
                    var close_low:=minf(-7.,skin.ymax-.22*skin.height)
                    shift=lerpf(close_low,close_high,progress*.65+smoothstep(0.,1.,progress)*.35)
                    var head:=_range(sheet,close_high,k,side,true)
                    var tail:=_range(sheet,close_low,k,side,true)
                    var mid:=_range(sheet,(close_low+close_high)*.5,k,side,true)
                    fits=maxf(head.x,maxf(tail.x,mid.x))+head.y<=slot-.4
                elif slot<skin.widest+gap+40.*floor_scale:fits=false
                s=_range(sheet,shift,k,side,true)
            else:
                if key=="glass" and not paired:
                    shift+=minf(9.8,deficit*.295)
                var lo:=floor_scale
                var hi:=1.
                for i in 8:
                    var mid:=(hi+lo)*.5
                    var pair:=_range(sheet,shift,mid,side,false)
                    if pair.x+pair.y>slot:hi=mid
                    else:lo=mid
                k=lo
                s=_range(sheet,shift,k,side,false)
            # With no lateral space, use the front of the feet in screen-space.
            # Never trade off a contact for readability, never clip a mark.
            if not fits or s.x+s.y>slot+.001:
                foreground=true
                _forward[token]=true
                k=.72 if moving or key=="glass" else .61 if key=="flare" else .69
                var top:=INF
                var lo:=INF
                var hi:=-INF
                for point in sheet:
                    top=minf(top,point.z)
                    lo=minf(lo,point.x)
                    hi=maxf(hi,point.y)
                var local:=0.
                if moving:local=(1.-progress)*16.
                var inset:float=(skin.ymax+gap+1.-top*k)+local
                var sep:float=clampf(minf(skin.widest*.70,slot-.5*(hi-lo)*k-1.),0.,skin.widest)*side
                if paired:
                    if key=="crystal":sep=-20.
                    elif key=="glass" or key.begins_with("seal"):sep=20.
                    else:inset+=42.
                var front:=Vector3(sep-(hi+lo)*.5*k*side,inset,k)
                if not moving:_moves[token]=front
                return front
    # Keep a flat trajectory for the cast. Recalculate only on a clip, camera
    # or neighbourhood change, never on a direction change.
    var result:=Vector3(s.x*side,shift,k)
    if not moving:_moves[token]=result
    return result

## Called before animation sampling. A group can be translated together without
## recalculating the arrangement. Takes world coordinates after camera projection.
## The free gap between two present bodies is shared only when both need that gap.
static func arrange(actors:Array,paired:bool=false)->void:
    var measures:=[]
    for a in actors:
        a.preflight()
        var global:Transform2D=a.get_global_transform_with_canvas()
        var sc:=absf(global.get_scale().x)
        var r:=Rect2(global.origin+a.skin.bounds.position*sc,a.skin.bounds.size*sc)
        measures.append([sc,global.origin,r,a.skin.widest*sc,maxf(2.55*sc,.95*sc+4.51)])
    for i in actors.size():
        var x:float=measures[i][1].x
        var sc:float=measures[i][0]
        var b:Rect2=measures[i][2]
        var g:float=measures[i][4]
        var cap:=NONE
        var contacts:=[]
        var cell:=FAR
        for j in actors.size():
            if j==i:continue
            var p:Rect2=measures[j][2]
            if p.end.y<b.position.y-23.*sc or p.position.y>b.end.y+13.*sc:continue
            var h:float=maxf(g,measures[j][4])+.5
            cell=minf(cell,absf(measures[j][1].x-x)*.5/sc)
            var right:=p.get_center().x>b.get_center().x
            var upto:=p.position.x if right else p.end.x
            if paired:
                var point:=lerpf(b.end.x,p.position.x,.62) if right else lerpf(p.end.x,b.position.x,.62)
                upto=point
                h*=.54
            var available:=((upto-x if right else x-upto)-h)/sc
            if right:cap.y=minf(cap.y,available)
            else:cap.x=minf(cap.x,available)
            if not paired and available<143.:
                contacts.append([j,right])
        var clearance:={}
        # Compute the border of each adjacent projected silhouette, moving together
        # as one formation. Rounding plus half a pixel is charged to both neighbours.
        for c in contacts:
            var j:int=c[0]
            var sign0:=1. if c[1] else -1.
            var other:Vector2=measures[j][1]
            var units:float=measures[j][0]
            var base:float=(measures[i][1].y-other.y)/units
            var side_rows:Dictionary=actors[j].skin.inflate((maxf(g,measures[j][4])+.5)/units)
            var q:float=cap.y if c[1] else cap.x
            for iy in range(-173,130):
                var outer:=0.
                var row:=floori(base+sc*iy/units)
                for a in range(row-1,row+1+ceili(sc/units)):
                    var pair:Vector2=side_rows.get(a,Vector2.ZERO)
                    outer=maxf(outer,pair.x if c[1] else pair.y)
                var available:=maxf(.0,((other.x-x)*sign0-outer*units)/sc-q)
                var v:Vector2=clearance.get(iy,NONE)
                if c[1]:v.y=minf(available,v.y)
                else:v.x=minf(available,v.x)
                clearance[iy]=v
        if paired and cell<actors[i].skin.widest+maxf(2.55,.95+4.51/sc)+20.:
            clearance["cell"]=cell
        actors[i].walls=clearance
        actors[i].limits=cap
        actors[i].reserve=paired

## A constant lane for all directions. Along that lane, approach the closest safe
## camera position for this *particular* cel. Lead broadening edges, trail
## narrowing ones; neither camera-side translation can jump on a turn.
## The maximum of cones is Lipschitz. Taking a weighted average over a
## higher cone retains that guarantee, including fractional raster positions.
static func _track(key:String)->Dictionary:
    if trajectories.has(key):return trajectories[key]
    var stamps:={}
    var values:Array=[]
    var loop:=key=="seal3"
    if key=="glass":values=range(0,120)
    elif key=="flare":values=range(1,43)
    elif key=="low":values=range(49,93)
    elif key=="high":values=range(97,141)
    elif key=="seal0":values=range(42,84)
    elif key=="seal1":values=range(84,124)
    elif key=="seal2":values=range(124,154)
    elif loop:values=range(154,191)
    for raw in values:
        var idx:int=raw if raw<186 else raw-144
        var row:={}
        if key=="glass":
            var f:=idx if idx<108 else idx+88
            Body.include(row,Body.table.D.get(str(f),[]),HINGE)
        elif key.begins_with("seal"):
            var half:=0 if key in ["seal0","seal2"] else 1
            Body.include(row,Body.table.BD[str(idx)][half],Vector2.ZERO,half*2-1)
        else:Body.include(row,Body.table.RA[str(idx)])
        var traces:=PackedVector3Array()
        for y in row:
            traces.append(Vector3(row[y].x,row[y].y,y))
        stamps[idx]=traces
    trajectories[key]=stamps
    return stamps

func follow(key:String,tick:int,side:int=1,paired:bool=false)->Vector3:
    var move:=place(key,side,0.,paired)
    var tag:=key+str(side)+str(paired)
    if banking or _forward.has(tag):
        # A narrow foreground strip only needs the final crest high enough.
        # Let the start of a long upward stroke sit nearer the toe line.
        if key in ["flare","low","high"]:
            var marks:PackedVector3Array=_track(key).get(tick,PackedVector3Array())
            if not marks.is_empty():
                var rise:=INF
                for p in marks:rise=minf(rise,p.z)
                var end:=42. if key=="flare" else 92. if key=="low" else 140.
                var u:=clampf((end-tick)/42.,.0,1.)
                var desired:=move.y-40.*move.z*u
                var limit_y:float=skin.ymax+gap+1.5-rise*move.z
                move.y=minf(move.y,maxf(desired,limit_y))
        return move
    if not _traces.has(tag):
        var art:=_track(key)
        var n:=art.size()
        var keys:=art.keys()
        var req:=PackedFloat32Array()
        var cone:=PackedFloat32Array()
        var speed:=.74 if key=="glass" else .63 if key.begins_with("seal") else .89
        var limit:=move.x*side
        var travel:=14. if key=="glass" else 11. if key.begins_with("seal") else 7.
        for t in keys:
            var val:=_range(art[t],move.y,move.z,side,false).x
            req.append(maxf(limit-travel,val))
        # Noncausal art-only lookahead. Never looks ahead at another actor or at game state.
        cone=req.duplicate()
        for i in range(1,n):cone[i]=maxf(cone[i],cone[i-1]-speed)
        for i in range(n-2,-1,-1):cone[i]=maxf(cone[i],cone[i+1]-speed)
        var path:={}
        for i in n:
            var sm:=.0
            for d in range(-3,4):
                sm+=(4.-absf(d))*cone[clampi(i+d,0,n-1)]
            var eased:=minf(limit,sm/16.+speed*1.25)
            path[keys[i]]=minf(limit,maxf(req[i],eased))*side
        _traces[tag]=path
    return Vector3(_traces[tag].get(tick,move.x),move.y,move.z)

## Edge-to-edge cells cannot support opposing left and right lanes at head height.
## Find the nearest space below the boots and curve the row around their contour.
## Half widths are projected centre distances, not constants for any one actor.
func _bank(key:String,side:int,fraction:float)->Vector3:
    var token:="bank"+key+str(side)
    var rise:=key=="crystal"
    var arc:=clampf(fraction,0.,1.)
    var tween:=arc*.55+smoothstep(.0,1.,arc)*.45
    if not _moves.has(token):
        var half:float=maxf(12.,float(flank["cell"])-2.2/zoom)
        var plate:PackedVector3Array=catalogue[key]
        var l:=INF
        var h:=-INF
        var y0:=INF
        var y1:=-INF
        for p in plate:
            l=minf(l,p.x)
            h=maxf(h,p.y)
            y0=minf(y0,p.z)
            y1=maxf(y1,p.z+1.)
        var width0:=h-l
        var mouth:float=half*.397
        var area:=half-mouth-2.6/zoom
        var little:=key.begins_with("seal")
        var blue:=key=="glass" or little
        var k:=minf((mouth*1.75 if blue else area)/width0,.69 if blue else .62 if rise else .555)
        if little:k=minf(k,.76)
        # Keep the original plate motion. Only the screen origin and uniform
        # reduction change. A left arrow still travels straight up, never down.
        var xc:=(.0 if blue else half-width0*k*.5)-(l+h)*k*.5
        var down:float=skin.ymax+gap+1.3-y0*k
        if little:
            # Both phases of the miniature keep the belt-line handoff in this small bay.
            down=skin.ymax+gap+16.-(y0+y1)*k*.5
            down=maxf(down,skin.ymax+gap+.8-y0*k)
        if not blue:
            down=-INF
            for p in plate:
                var edge:=xc+p.x*k
                var foot_row:float=skin.ymin-gap
                for index in range(ceili(skin.ymax+gap+1.),floori(skin.ymin-gap)-1,-1):
                    var bound:Vector2=profile.get(index,Vector2(-INF,-INF))
                    if edge<=(bound.x if side<0 else bound.y):
                        foot_row=index+1.4
                        break
                down=maxf(down,foot_row-p.z*k)
            if rise:
                down=maxf(down,skin.ymax-18.)
                down+=minf(20.,skin.height*.19)
        _moves[token]=Vector3(xc*side,down,k)
    var tile:Vector3=_moves[token]
    if rise:tile.y-=minf(20.,skin.height*.19)*tween
    return tile
