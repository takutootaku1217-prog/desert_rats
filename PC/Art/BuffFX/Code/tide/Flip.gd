extends RefCounted
## The new books share the same origin as the Arc drawings. Extra room over the hood.
static var cache:Dictionary={}
const CODES:=["TD","TH","TL"]
var pitch:=2.0
var pages:Array[ImageTexture]=[]
var frames:Array=[]
var num_bytes:=0

static func get_book(code:String,root_path:String=""):
    assert(code in CODES)
    var key:=root_path+"/"+code
    if cache.has(key):return cache[key]
    var book=new()
    var folder:=("res://fx/pages" if root_path.is_empty() else root_path).path_join(code)
    var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"/index.json"))
    book.pitch=meta.pitch
    book.frames=meta.cells
    assert(meta.fps==60 and book.frames.size()==3)
    for tex in meta.pages:
        var img:=Image.new()
        var result:=img.load_png_from_buffer(FileAccess.get_file_as_bytes(folder.path_join(tex)))
        if result!=OK:
            push_error("Missing atlas "+code+" / "+tex)
            return null
        if not meta.get("ready_border",false):img.fix_alpha_edges()
        img.generate_mipmaps()
        book.num_bytes+=img.get_data_size()
        book.pages.append(ImageTexture.create_from_image(img))
    assert(book.frames[0].size()==(61 if code=="TD" else 97 if code=="TH" else 98))
    for layer in book.frames:assert(layer.size()==book.frames[0].size())
    cache[key]=book
    return book

func expose(sprite:Sprite2D,plane:int,t:int,alpha:float)->void:
    if t<0 or t>=frames[plane].size() or alpha<.0001:
        sprite.hide()
        sprite.texture=null
        return
    var cell:Array=frames[plane][t]
    if not cell.size():
        sprite.hide()
        sprite.texture=null
        return
    sprite.texture=pages[int(cell[0])]
    sprite.offset=Vector2(cell[5],cell[6])
    sprite.region_rect=Rect2(cell[1],cell[2],cell[3],cell[4])
    sprite.scale=Vector2.ONE/pitch
    sprite.modulate.a=alpha
    sprite.show()

static func clear()->void:
    cache.clear()
