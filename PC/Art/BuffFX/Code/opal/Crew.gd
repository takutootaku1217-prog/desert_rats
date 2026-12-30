extends RefCounted
## Switch an unmodified Yellow host to one of the port validation sprites.
## Inputs are sprite pages, not per-character attachment anchors.
const Y=preload("res://actors/Yellow.gd")
const IDS=["yellow","pico","punch","carry","eco"]
const NAMES=["黄色目","ピコル","パンチ","キャリーボット","エコボット"]
# Original cast.gd preview timings and shadow projection, never used by marker placement.
const BEATS=[.67,.69,.80,1.05,.61]
const DIM=[136.,136.,136.,128.,118.]
static var pages={}
static func page(id:int,mode:int,shadow:bool)->Texture2D:
    var key:=id*16+mode*2+int(shadow)
    if not pages.has(key):
        if id==0:
            pages[key]=([Y.SHADE_POSE,Y.SHADE_WALK,Y.SHADE_A,Y.SHADE_B] if shadow else [Y.POSE,Y.WALK,Y.PICK_A,Y.PICK_B])[mode]
        else:
            var path:="res://cast/"+str(IDS[id])+"_"+("pose" if mode==0 else "walk")+("_s" if shadow else "")+".png"
            pages[key]=load(path)
    return pages[key]

static func insert(hero:Node2D,id:int,d:int,mode:int,time:float)->void:
    var u:=0 if mode==0 else 1
    var idx:=d if u==0 else posmod(floori((time+.0000001)*16./float(BEATS[id])),16)
    var cell:=Vector2(idx,0 if u==0 else d)
    hero._page=-2
    hero._book=false
    hero.last_direction=d
    hero.pose_index=idx
    hero.body.texture=page(id,u,false)
    hero.body.scale=Vector2.ONE
    hero.body.offset=-Vector2(64,96)
    hero.body.region_rect=Rect2(cell*128.,Vector2(128,128))
    hero.shade.texture=page(id,u,true)
    hero.shade.scale=Vector2.ONE*float(DIM[id])*1472./(192.*896.)
    hero.shade.region_rect=Rect2(cell*Vector2(144,80),Vector2(144,80))
    hero.touch.scale=Vector2(1.,.5625)*(1.2 if id>=3 else 1.)

static func sources(id:int,book:bool,tools:bool)->Array:
    # Each set is [texture, number of cells, pivot within a cell, rendered pitch].
    # New rigs use the same contract with no inferred anchors on the head or hands.
    var out:=[]
    if id==0 and book:
        out.append([Y.BOOK,Vector2i(8,1),Vector2(176,376.*352./536.),Vector2.ONE*(134./352.)])
        return out
    for k in (4 if id==0 and tools else 2):
        out.append([page(id,k,false),Vector2i(8,1) if k==0 else Vector2i(16,8),Vector2(64,96),Vector2.ONE])
    return out
