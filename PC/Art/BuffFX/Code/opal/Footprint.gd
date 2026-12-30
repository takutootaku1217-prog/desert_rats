extends RefCounted
## Motion swept outline in camera pixels before the last world-to-screen scale.
## Rows contain the true outermost occupied texels of each clip, never the atlas cell rectangle.
const Crew=preload("res://opal/Crew.gd")
static var memo:Dictionary={}
static var silhouette:Dictionary={}
static var table:Dictionary={}
var bounds:=Rect2()
var rows:Dictionary={}
var frames:=0
var tag:=""
var height:=0.
var widest:=0.
var xmin:=INF
var xmax:=-INF
var ymin:=INF
var ymax:=-INF
var signal_rows:Dictionary={}

static func get_skin(id:int,book:bool=false,tool:bool=false):
    var tab:="%d%s%s"%[id,"P" if book and id==0 else "G","X" if tool and id==0 else ""]
    if not memo.has(tab):memo[tab]=read_clips(Crew.sources(id,book,tool),tab)
    return memo[tab]

## Generic input for another actor. Any number of sheets, arbitrary cell count and foot pivot.
static func read_clips(clips:Array,label:String=""):
    var m=new()
    m.tag=label
    for spec in clips:m.append_sheet(spec[0],spec[1],spec[2],spec[3])
    m.finalize()
    return m

func append_sheet(tex:Texture2D,tiles:Vector2i,anchor:Vector2,pitch:Vector2)->void:
    var input:=tex.get_image()
    if input.is_compressed():input.decompress()
    if input.get_format()!=Image.FORMAT_RGBA8:input.convert(Image.FORMAT_RGBA8)
    var raw:=input.get_data()
    var size:=input.get_size()
    assert(size.x%tiles.x==0 and size.y%tiles.y==0)
    var tile:=size/tiles
    frames+=tiles.x*tiles.y
    for row in tile.y:
        var lo:int=tile.x
        var hi:int=-1
        for v in tiles.y:
            var p:=4*((v*tile.y+row)*size.x)+3
            for u in tiles.x:
                var t:=p+4*tile.x*u
                # The interval so far is already occupied by another pose: skip its interior.
                for i in lo:
                    if raw[t+4*i]:
                        lo=i
                        break
                for i in range(tile.x-1,hi,-1):
                    if raw[t+4*i]:
                        hi=i
                        break
        if hi<lo:continue
        var left:=(lo-anchor.x)*pitch.x
        var right:=(hi+1.-anchor.x)*pitch.x
        var top:=(row-anchor.y)*pitch.y
        var bot:=top+pitch.y
        for i in range(floori(top),ceili(bot)):
            var prev:Vector2=rows.get(i,Vector2(INF,-INF))
            rows[i]=Vector2(minf(prev.x,left),maxf(prev.y,right))
        xmin=minf(xmin,left)
        ymin=minf(ymin,top)
        xmax=maxf(xmax,right)
        ymax=maxf(ymax,bot)

func finalize()->void:
    assert(xmin<xmax and ymin<ymax,"An empty sprite cannot define a support interval.")
    height=ymax-ymin
    widest=maxf(xmax,-xmin)
    bounds=Rect2(xmin,ymin,xmax-xmin,height)

## Precompute the disk expansion for subpixel registration, mip footprint, and a visible gap.
## On steep slopes bound the derivative of the support function. This gives an approaching
## crystal a little lead-in to a protrusion before it reaches the actual shoulder.
func inflate(gap:float)->Dictionary:
    var q:=ceili(8.*gap)
    if signal_rows.has(q):return signal_rows[q]
    var out:Dictionary={}
    var r:=q/8.
    for i in rows:
        var p:Vector2=rows[i]
        for j in range(-ceili(r)-1,ceili(r)+2):
            var dy:=maxf(0.,absf(j)-1.)
            if dy>r:continue
            var dx:=sqrt(maxf(.0,r*r-dy*dy))
            var before:Vector2=out.get(i+j,Vector2(-INF,-INF))
            out[i+j]=before.max(Vector2(-p.x,p.y)+Vector2.ONE*dx)
    var start:=floori(ymin)-ceili(r)-1
    var stop:=ceili(ymax)+ceili(r)+1
    for side in [-1,1]:
        var prev:=Vector2(-INF,-INF)
        var seq=range(start,stop+1) if side==1 else range(stop,start-1,-1)
        for i in seq:
            prev=prev.max(out.get(i,Vector2(-INF,-INF)))
            out[i]=prev
            prev-=Vector2.ONE*.78
    if signal_rows.size()>=24:signal_rows.clear()
    signal_rows[q]=out
    return out

static func include(item:Dictionary,table:Array,pivot:Vector2=Vector2.ZERO,mirror:int=1)->void:
    for i in range(0,table.size(),3):
        var y:=float(table[i])-pivot.y
        var x1:=(float(table[i+1])-pivot.x)*mirror
        var x2:=(float(table[i+2])-pivot.x)*mirror
        var prior:Vector2=item.get(y,Vector2(INF,-INF))
        item[y]=Vector2(minf(prior.x,minf(x1,x2)),maxf(prior.y,maxf(x1,x2)))

static func shape_catalogue()->Dictionary:
    if not silhouette.is_empty():return silhouette
    var path:="res://fx/pages/"
    var sheets:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+"Contours.json"))
    table=sheets
    var lip:Array=JSON.parse_string(FileAccess.get_file_as_string(path+"Lip.json"))
    var out={"crystal":{},"glass":{},"flare":{},"low":{},"high":{}}
    include(out.crystal,lip,Vector2(0,-44))
    for row in sheets.D.values():include(out.glass,row,Vector2(10.5,-12.5))
    for t in sheets.RA:
        var n:=int(t)
        include(out["flare" if n<49 else "low" if n<97 else "high"],sheets.RA[t])
    for k in 4:out["seal"+str(k)]={}
    # Keep four original miniature excursions intact, including the departing tail at the wrap.
    for key in sheets.BD:
        var tick:=int(key)
        for flank in 2:
            var n:=(0 if tick<100 else 2) if flank==0 else (3 if tick<60 or tick>=153 else 1)
            include(out["seal"+str(n)],sheets.BD[key][flank],Vector2.ZERO,flank*2-1)
    for key in out.keys():
        var data:Dictionary=out[key]
        var flat:=PackedVector3Array()
        for y in data:
            flat.append(Vector3(data[y].x,data[y].y,y))
        assert(not flat.is_empty(),key)
        silhouette[key]=flat
    return silhouette

static func clear()->void:
    memo.clear()
    silhouette.clear()
    table.clear()
