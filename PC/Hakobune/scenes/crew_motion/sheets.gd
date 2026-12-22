extends RefCounted
## Rows are headings; each timeline entry indexes a cell in that row.
const DIRECTIONS := ["S","SE","E","NE","N","NW","W","SW"]

static func direction(motion: Vector2, last: int) -> int:
	if motion.is_zero_approx(): return last
	return posmod(roundi((PI/2.0-motion.angle())/(PI/4.0)),8)


static func build(spec: Dictionary) -> SpriteFrames:
	if spec.get("directions",[]) != DIRECTIONS: return null
	var cell := Vector2(spec.cell[0],spec.cell[1])
	if cell.x<=0 or cell.y<=0 or not Rect2(Vector2.ZERO,cell).has_point(Vector2(spec.foot[0],spec.foot[1])):
		return null
	var library := SpriteFrames.new()
	library.remove_animation(&"default")
	for key in spec.actions:
		var clip: Dictionary = spec.actions[key]
		if clip.timeline.is_empty() or clip.fps<=0: return null
		if key=="mine" and (clip.fps!=24 or clip.events.get("contact",-1)!=14): return null
		for tick in clip.events.values():
			if tick<0 or tick>=clip.timeline.size() or tick!=int(tick): return null
		var sheet := load(clip.texture) as Texture2D
		if sheet==null or sheet.get_height()<8*cell.y: return null
		for row in DIRECTIONS.size():
			var name := StringName(key+"_"+DIRECTIONS[row])
			library.add_animation(name)
			library.set_animation_speed(name,clip.fps)
			library.set_animation_loop(name,clip.loop)
			var frames := {}
			for col in clip.timeline:
				if col<0 or int(col)!=col or (col+1)*cell.x>sheet.get_width(): return null
				if not frames.has(col):
					var frame := AtlasTexture.new()
					frame.atlas=sheet
					frame.region=Rect2(Vector2(col,row)*cell,cell)
					frame.filter_clip=true
					frames[col]=frame
				library.add_frame(name,frames[col])
	return library
