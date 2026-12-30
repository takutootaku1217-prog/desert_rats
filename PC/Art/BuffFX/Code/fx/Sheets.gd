extends RefCounted
## Unmodified atlas pages are shared by all roles. Load the packaged PNG files
## explicitly so the validation project does not transcode them on first import.
static var _cache:Dictionary={}
const IDS:=["A","D","S","BA","BD","BS","RA","RS"]
var pages:Array=[]
var cells:Array=[]
var pitch:=2.
var bytes:=0
var id:=""

static func open(key:String,folder:String=""):
    assert(key in IDS)
    var token:=folder+"|"+key
    if _cache.has(token):return _cache[token]
    var book=new()
    book.id=key
    var dest:=folder if not folder.is_empty() else "res://fx/pages"
    var root:=dest.path_join(key)
    var text:=FileAccess.get_file_as_string(root.path_join("index.json"))
    if text.is_empty():
        push_error("Missing atlas "+root)
        return null
    var info:Dictionary=JSON.parse_string(text)
    book.pitch=float(info.pitch)
    for f in info.pages:
        var data:=FileAccess.get_file_as_bytes(root.path_join(f))
        var img:=Image.new()
        var err:=img.load_png_from_buffer(data)
        if err!=OK:
            push_error("Cannot read "+root.path_join(f))
            return null
        if not info.get("ready_border",false):img.fix_alpha_edges()
        img.generate_mipmaps()
        book.bytes+=img.get_data_size()
        book.pages.append(ImageTexture.create_from_image(img))
    var source:Array=info.cells
    if key=="RA":
        assert(info.get("rear","")=="R_Heat","Use the independent back-only heat plate")
        for c in source[1]:assert(c.is_empty() or c[0]>=1)
        for c in source[2]:assert(c.is_empty() or c[0]==0)
    if key.length()==1:
        assert(source.size()==2)
        var empty:Array=[]
        empty.resize(240)
        empty.fill([])
        book.cells=[source[0],source[1],empty]
    else:
        assert(source.size()==3)
        book.cells=[source[1],source[2],source[0]]
    for layer in book.cells:assert(layer.size()==240)
    _cache[token]=book
    return book

func place(plate:Sprite2D,side:int,t:int,amount:float=1.,facing:int=1)->void:
    if t<0 or amount<=0.00001:
        plate.hide()
        plate.texture=null
        return
    var rect:Array=cells[side][t]
    plate.visible=not rect.is_empty()
    if not plate.visible:
        plate.texture=null
    else:
        plate.texture=pages[int(rect[0])]
        plate.region_rect=Rect2(rect[1],rect[2],rect[3],rect[4])
        plate.offset=Vector2(rect[5],rect[6])
        # Mirroring is relative to the soles. Never use the heading of the actor.
        plate.transform=Transform2D(Vector2(facing/pitch,0),Vector2(0,1./pitch),Vector2.ZERO)
        plate.modulate.a=amount

static func clear()->void:
    _cache.clear()
