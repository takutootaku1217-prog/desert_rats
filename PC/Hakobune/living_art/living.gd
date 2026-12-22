extends RefCounted
## Foot coordinates are in the caller's space. Atlas contains variable-size cells
## with an integer pivot for every sample. Caller draws one shadow below the feet.
const Atlas = preload("res://living_art/atlas.gd")
const Compass = preload("res://scenes/crew_motion/sheets.gd")
const STEPS := {"goat":16., "neck":24., "glider":16., "claw":22., "hare":16., "bug":14.}
const RUN := {"goat":31., "neck":36., "glider":25., "claw":38., "hare":26., "bug":22., "boar":28.}
const LOOPS := ["walk","run","idle","graze","rest","prowl","sniff","swim"]
const REFERENCE := {
	"goat":preload("res://jade_wildlife/66/frames.tres"),
	"boar":preload("res://jade_wildlife/68/frames.tres"),
	"hare":preload("res://jade_wildlife/64/frames.tres")
}

## For a tall foreground animal, overlap holds the Y of the hidden
## neighbour and the lowest alpha needed there. Keep the crown opaque
## when the neighbour is behind the belly and vice versa. Interpolate
## between four heights without allocating a mask, texture or material.
static func _overlap(c:Node2D,sheet:Texture2D,dest:Rect2,src:Rect2,rate:float,tint:Color,overlap:Vector2)->void:
	var size:=sheet.get_size()
	var u:=src.position.x/size.x
	var v:=src.end.x/size.x
	var left:=dest.position.x
	var right:=dest.end.x
	var y:=dest.position.y
	var top:=src.position.y/size.y
	var ink:=tint
	ink.a=minf(tint.a,lerpf(overlap.y,1.,smoothstep(12.,28.,absf(y-overlap.x)/rate)))
	for offset:float in [-28.,-12.,12.,28.,INF]:
		var end:=minf(dest.end.y,overlap.x+offset*rate)
		if end<=y:continue
		var bottom:float=(src.position.y+(end-dest.position.y)*src.size.y/dest.size.y)/size.y
		var shade:=tint
		shade.a=minf(tint.a,lerpf(overlap.y,1.,smoothstep(12.,28.,absf(end-overlap.x)/rate)))
		c.draw_primitive([Vector2(left,y),Vector2(right,y),Vector2(right,end),Vector2(left,end)],
			[ink,ink,shade,shade],[Vector2(u,top),Vector2(v,top),Vector2(v,bottom),Vector2(u,bottom)],sheet)
		if end>=dest.end.y:break
		ink=shade
		top=bottom
		y=end

static func draw(c:Node2D,kind:String,foot:Vector2,facing:int,scale:float,action:String,phase:float,tint:Color=Color.WHITE,overlap:Vector2=Vector2(INF,1.))->void:
	var dir:=posmod(facing,8)
	var rate:=roundf(scale*80.)/80.
	var loop:=action in LOOPS
	var pos:=fposmod(phase,1.0) if loop else clampf(phase,0.,1.)
	if Atlas.DATA.has(kind):
		var item:Dictionary=Atlas.DATA[kind]
		var spans:Dictionary=item.actions
		# The original Jade animals also keep their legacy SpriteFrames.
		if not spans.has(action) and not REFERENCE.has(kind):
			action="idle" if spans.has("idle") else "swim"
		if spans.has(action):
			var frames:Array=spans[action]
			var frame:=mini(int(pos*frames[1]),frames[1]-1)
			var k:int=((frames[0]+frame)*8+dir)*6
			var rects:Array=item.rects
			var src:=Rect2(rects[k],rects[k+1],rects[k+2],rects[k+3])
			var pivot:=Vector2(rects[k+4],rects[k+5])
			var dest:=Rect2((foot-pivot*rate).round(),(src.size*rate).round())
			if overlap.y<tint.a:
				_overlap(c,item.sheet,dest,src,rate,tint,overlap)
			else:
				c.draw_texture_rect_region(item.sheet,dest,src,tint)
			return
	# Unchanged companion strips and legacy poses keep their original pivots.
	if not REFERENCE.has(kind):return
	var lib:SpriteFrames=REFERENCE[kind]
	var tag:=StringName(action+"_"+Compass.DIRECTIONS[dir])
	if not lib.has_animation(tag):
		tag=StringName("idle_"+Compass.DIRECTIONS[dir])
	var count:=lib.get_frame_count(tag)
	var index:=mini(int(pos*count),count-1)
	if action=="attack" and kind=="goat":
		# F6 contacts halfway through, then play the full recovery to F13.
		index=roundi(pos*12.) if pos<=.5 else roundi(6.+(pos-.5)*2.*(count-7))
	var tex:=lib.get_frame_texture(tag,index)
	var dest:=Rect2((foot-Vector2(40,64)*rate).round(),Vector2.ONE*roundf(80.*rate))
	if overlap.y<tint.a and tex is AtlasTexture:
		var cell:=tex as AtlasTexture
		_overlap(c,cell.atlas,dest,cell.region,rate,tint,overlap)
		return
	c.draw_texture_rect(tex,dest,false,tint)
