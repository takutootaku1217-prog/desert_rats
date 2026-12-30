extends RefCounted
## Additional planes only. Old atlas reader, D, Sweep and all combat-agnostic Boon pages stay untouched.
const ROOT="res://fx/pages"
const IDS=["OC","OJ","OS","OD","OR","OB","OG"]
static var cache={}
static var wind:ImageTexture
var sheets:Array[ImageTexture]=[]
var frames:Array
var pitch:float
var size_bytes:=0

static func png(path:String,mip:bool=true,border:bool=false)->ImageTexture:
    var im:=Image.new()
    var err:=im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
    assert(err==OK,path)
    if mip:
        if not border:im.fix_alpha_edges()
        im.generate_mipmaps()
    return ImageTexture.create_from_image(im)

static func flow()->ImageTexture:
    if not wind:wind=png(ROOT+"/Current.png",false)
    return wind

static func read(id:String,hd:String=""):
    assert(id in IDS)
    var path:=hd.path_join(id) if hd!="" and id in ["OC","OJ","OS"] else ROOT.path_join(id)
    if cache.has(path):return cache[path]
    var b=new()
    var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+"/index.json"))
    b.frames=data.cells
    b.pitch=data.pitch
    for file in data.pages:
        var tex:=png(path.path_join(file),true,data.get("ready_border",false))
        b.sheets.append(tex)
        b.size_bytes+=int(tex.get_width()*tex.get_height()*16./3.)
    cache[path]=b
    return b

func expose(plate:Sprite2D,layer:int,t:int,opacity:float=1.)->bool:
    plate.hide()
    if t<0 or t>=frames[layer].size() or opacity<=.00001:return false
    var rc:Array=frames[layer][t]
    if rc.is_empty():return false
    plate.texture=sheets[int(rc[0])]
    plate.region_rect=Rect2(rc[1],rc[2],rc[3],rc[4])
    plate.offset=Vector2(rc[5],rc[6])
    plate.transform=Transform2D(0.,Vector2.ONE/pitch,0.,Vector2.ZERO)
    plate.modulate=Color(1.,1.,1.,opacity)
    plate.show()
    return true

static func clear()->void:
    cache.clear()
    wind=null
