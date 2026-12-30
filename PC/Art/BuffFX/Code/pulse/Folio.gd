extends RefCounted
## Shared textures. The sheet of body poses and the sheet of FX are independent.
static var books:Dictionary={}
static var resident:int=0

static func open(key:String)->Dictionary:
    if books.has(key):return books[key]
    var is_ink:bool=key=="Ink"
    var home:String="res://media/"+key+"/"
    var source:String="Exposure.json" if is_ink else "Humanoid.json"
    var atlas:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(home+source))
    if not is_ink and FileAccess.file_exists(home+"Soles.json"):
        var soles:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(home+"Soles.json"))
        for id in atlas.cells:atlas.cells[id]["sole"]=soles[id]
    var textures:=[]
    var mem:int=0
    for page in atlas.pages:
        var picture:=Image.new()
        var error:=picture.load_png_from_buffer(FileAccess.get_file_as_bytes(home+page.file))
        if error!=OK:
            push_error("Missing "+home+page.file)
            return {}
        assert(picture.get_width()==int(page.width) and picture.get_height()==int(page.height))
        picture.fix_alpha_edges()
        picture.generate_mipmaps()
        mem+=picture.get_data_size()
        textures.append(ImageTexture.create_from_image(picture))
    atlas["textures"]=textures
    atlas["bytes"]=mem
    resident+=mem
    if is_ink:
        for id in atlas.groups:
            var track:Dictionary=atlas.groups[id]
            var strip:Array=[]
            for cue in track["keys"]:
                assert(strip.size()==int(cue[0]))
                for tick in int(cue[2]):strip.append(cue[1])
            assert(strip.size()==int(track.end))
            track["strip"]=strip
    books[key]=atlas
    return atlas

static func mount(tex:Texture2D,paper:Sprite2D,tile:Array)->void:
    paper.texture=tex
    paper.region_rect=Rect2(tile[1],tile[2],tile[3],tile[4])
    paper.offset=Vector2(tile[5],tile[6])

static func sprite(node:Node,tag:String,layer:int=0)->Sprite2D:
    var paper:=Sprite2D.new()
    paper.name=tag
    paper.centered=false
    paper.region_enabled=true
    paper.region_filter_clip_enabled=true
    paper.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    paper.visible=false
    paper.z_index=layer
    node.add_child(paper)
    return paper

static func xy(pair:Array,i:int=0)->Vector2:
    return Vector2(pair[i],pair[i+1])

static func eyes(skin:Dictionary)->Vector4:
    return Vector4(skin.eyes[0][0],skin.eyes[0][1],skin.eyes[1][0],skin.eyes[1][1])
