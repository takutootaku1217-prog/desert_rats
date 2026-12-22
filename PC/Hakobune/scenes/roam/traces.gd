extends RefCounted
## Old fur or a shed skin points to a habitat, never a live position.
## Use fixed terrain, never the wildlife RNG or a player's position.
const SPECIES := ["neck","glider"]
const COMPASS := ["東","南東","南","南西","西","北西","北","北東"]
const SWEEP := [0.,.39,-.39,.78,-.78,1.18,-1.18,1.57,-1.57,1.96,-1.96,2.36,-2.36,2.75,-2.75,PI]
var atlas:Dictionary={}

static func animal(m:Dictionary)->bool:
	return m.rare and m.kind in SPECIES and not m.dead and not m.tamed

static func _open_view(f,p:Vector2)->bool:
	if not "nodes" in f or not f.nodes:return true
	# Loose loot, depletion and regrowth cannot reroll a sign on re-entry.
	var sites=f.nodes
	if not sites is Object or not sites.has_method("rect"):return true
	for k in sites.nearby(Rect2(p-Vector2(92,32),Vector2(184,170))):
		if sites.all[k].loose:continue
		if sites.rect(k).grow(17.).has_point(p):return false
	return true

static func _approach(f,home:Vector2,shed:Vector2)->bool:
	# A long path to a map seam is a dead end if every approach reveals
	# the animal first. Prefer a clear landing beyond the shed, within
	# sight of the clue but comfortably outside the 370px wildlife radius.
	var dir:=home.direction_to(shed)
	for distance:float in [149.,265.]:
		for turn:float in [0.,.78,-.78,1.15,-1.15]:
			var p:Vector2=(shed+dir.rotated(turn)*distance).round()
			if p.distance_squared_to(home)<400.*400.:continue
			if not f.terrain.harvest_ground(p) or not f.terrain.same_area(p,shed):continue
			if f.terrain._clear(shed,p,0):return true
	return false

static func _path(f,home:Vector2)->Array:
	var inward:Vector2=home.direction_to(f.BASE)
	var best_score:=-INF
	var best:=[]
	for turn:float in SWEEP:
		var dir:=inward.rotated(turn)
		var previous:=home
		var path:=[]
		var open_count:=0
		# Never send a player through a cliff, closed gate or tidal path.
		# Prefer the approach from camp and footprints in open ground.
		for j in range(1,9):
			var q:Vector2=(home+dir*(22.+36.*j)+dir.orthogonal()*sin(j*.86)*13.).round()
			if not f.terrain.harvest_ground(q) or not f.terrain.same_area(home,q):break
			if not f.terrain._clear(previous,q,0):break
			previous=q
			path.append(q)
			if not _open_view(f,q):continue
			open_count+=1
			if path.size()<3:continue
			var score:=float(path.size()+open_count)+cos(turn)*5.
			if score+24.<=best_score:continue
			if _approach(f,home,q):score+=24.
			if score>best_score:
				best=path.duplicate()
				best_score=score
	return best

static func add(w,m:Dictionary)->void:
	if not animal(m):return
	var path:=_path(w.f,m.home)
	for i in path.size():
		var p:Vector2=path[i]
		var face:Vector2=p.direction_to(path[i-1] if i>0 else m.home)
		w.signs.append({"pos":p,"face":face,"route":p.direction_to(path[0]),"id":m.id,"kind":m.kind,"brood":m.generation,
			"shed":i==path.size()-1,"gold":true})

static func current(mark:Dictionary,m:Dictionary)->bool:
	return animal(m) and m.generation==mark.brood

static func _direction(face:Vector2)->int:
	return posmod(roundi(face.angle()*4./PI),8)

const DETAILS:=["琥珀色の毛　大きな足あと","若葉色のぬけがら　三本の爪あと","琥珀の抜け殻　足あと","金色の抜け殻　足あと"]

static func feature(mark:Dictionary,rare:bool)->int:
	if not mark.has("brood"):return 3 if rare else 2
	return 0 if mark.kind=="neck" else 1

static func heading(mark:Dictionary)->int:
	return _direction(mark.route if mark.has("route") else mark.face)

static func describe(which:int,direction:int)->String:
	return DETAILS[which]+"が"+COMPASS[direction]+"へ"

static func clue(mark:Dictionary,rare:bool=true)->String:
	return describe(feature(mark,rare),heading(mark))

static func tell(f,s:String,point:Vector2)->void:
	if f.has_method("rumor"):f.rumor(s,point)
	else:f.report(s,point)

const AMBER := [
	"........gg.......................",
	".......gljg.........p............",
	"......glllg.......pyy.......gg...",
	"......gltg......pyyo.......glg...",
	"......ttbg....pyyyo..yp...glgt...",
	"..ggg..br....pyoyy..yyp..gllgt...",
	".gljlg..r...pyoryoopyp..ggtgt....",
	"..gtllt.rr..yoorroyyo..ttbt......",
	"...tggtb.rryoroyoyyo..rb.........",
	"......tbbrroyyryoor..rr....g.....",
	"....tt..brtoyoyorr..or...glgg....",
	"..y..ttbbrrooorr..rorbtgllg......",
	"...oo...tberrrbroor..btttt.......",
	".....o..rerrborrr.........op.....",
	".gt...rrebbrrb....g......oo......",
	"....rrobbt......ttt...r..........",
	"...erbb...g.......t..........gt..",
	"..........t......................"]
const HUSK := [
	".................................",
	".......gjjjgg..........lj........",
	".....gjllglllg........ljg..g.....",
	"....jlgttgggllg.....gljt..lt.....",
	"...glgt...tgglg....gljt..lgt.....",
	"...jgt.....tlgg...tjllg.glgt.....",
	"..glgt....gjlgt...gglgtglgt......",
	"..glt....gjggt....tlgtlggt.......",
	"...gt....tgt....gjlgllggt...g....",
	"...lgt.........gljgtttgt...lg....",
	"....jgg......ggllt........gt.....",
	"....gljgt..gjlgjg...bt...........",
	".....ggljggggtlgt...tlgg..j......",
	"..g...tggljgttgt.....gt..gt......",
	".gltt....ttttt....j.........gt...",
	"..t....b.........tgt..b..........",
	"...........gg....................",
	"...........t....................."]
const PALETTE := {
	"b":Color("34252a"),"e":Color("784127"),"r":Color("9c4f22"),"o":Color("f78824"),
	"y":Color("ffd14c"),"p":Color("fff6c7"),"t":Color("236043"),"g":Color("61ac37"),
	"l":Color("b8ed45"),"j":Color("f5ffb7")}

func _shed(kind:String)->Texture2D:
	var rows:Array=AMBER if kind=="neck" else HUSK
	var im:=Image.create(38,22,false,Image.FORMAT_RGBA8)
	for y in range(10,21):
		for x in range(1,37):
			var d:=(Vector2(x-19,y-15)/Vector2(18.,5.5)).length_squared()
			if d<1.:im.set_pixel(x,y,Color("261f225f") if d>.62 else Color("25201798"))
	for y in rows.size():
		var line:String=rows[y]
		for x in line.length():
			if line[x]==".":continue
			var pos:=Vector2i(x+2,y+2)
			for dir:Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
				if im.get_pixelv(pos+dir).a<1.:im.set_pixelv(pos+dir,Color("222021"))
			im.set_pixelv(pos,PALETTE[line[x]])
	return ImageTexture.create_from_image(im)

func _step(kind:String,octant:int)->Texture2D:
	# Two split hoof impressions or three sharp toes. Bake eight
	# headings once to avoid a polygon fan per visible print per frame.
	var im:=Image.create(24,24,false,Image.FORMAT_RGBA8)
	var dir:=Vector2.from_angle(octant*PI*.25)
	var side:=dir.orthogonal()
	var neck:=kind=="neck"
	for x in 24:
		for y in 24:
			var offset:=Vector2(x-12,y-12)
			var v:=Vector2(offset.dot(side),offset.dot(dir))
			var d:=99.
			if neck:
				for flank:float in [-1.,1.]:
					var u:=v-Vector2(flank*4.,flank*1.5)
					u.x+=flank*u.y*.21
					d=minf(d,(u/Vector2(3.,5.)).length())
			else:
				d=(Vector2(v.x,v.y+3.)/Vector2(3.8,2.5)).length()
				for toe:float in [-1.,0.,1.]:
					var u:=v-Vector2(toe*3.8,3.2-absf(toe)*2.)
					u.x-=toe*u.y*.35
					d=minf(d,(u/Vector2(1.25,4.6)).length())
			if d<1.32:im.set_pixel(x,y,Color("271f23"))
			if d<.92:im.set_pixel(x,y,Color("eb9938") if neck else Color("85d959"))
			if d<.52:im.set_pixel(x,y,Color("ffe293") if neck else Color("e1ffad"))
	return ImageTexture.create_from_image(im)

func draw(c:Node2D,mark:Dictionary,fade:float,clock:float)->void:
	var kind:String=mark.kind
	var shed:bool=mark.get("shed",false)
	var octant:=-1 if shed else _direction(mark.face)
	var key:=kind+str(octant)
	if not atlas.has(key):atlas[key]=_shed(kind) if shed else _step(kind,octant)
	var tex:Texture2D=atlas[key]
	var at:Vector2=mark.pos
	var scale:=1.35 if shed else (1. if mark.has("shed") else .76)
	var sz:Vector2=(tex.get_size()*scale).round()
	var shift:=Vector2(0,-7) if shed else Vector2.ZERO
	c.draw_texture_rect(tex,Rect2((at-sz*.5+shift).round(),sz),false,Color(1.,1.,1.,fade))
	if not shed:return
	var glow:=sin(clock*3.1+at.x*.27)
	if glow<.42:return
	var edge:=Vector2(6,-15) if kind=="neck" else Vector2(-8,-16)
	var span:=roundf(glow*4.)
	c.draw_rect(Rect2(at+edge-Vector2(span,1),Vector2(span*2.,2)),Color("fff8c4"))
	c.draw_rect(Rect2(at+edge-Vector2(1,span+1),Vector2(2,span*2.+2)),Color("fff8c4"))
	c.draw_rect(Rect2(at+edge-Vector2.ONE,Vector2.ONE*2.),Color.WHITE)
