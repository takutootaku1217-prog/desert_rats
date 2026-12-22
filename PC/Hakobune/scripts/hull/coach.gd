extends RefCounted
## Standard two-deck vehicle. The chassis master is 1088 by 434 world pixels.
## Its deck coordinates land at Y 354/482. Running gear always touches Y 548.
## See art/hull/build.py to redraw the source plates and accessories together.
const Atlas = preload("res://scripts/hull/regions.gd")
const Lane = preload("res://scripts/travel_lane_presentation.gd")
const TowArt = preload("res://bridge/recovery_trailer_art.gd")
const PLATE := "res://assets/hull/hull.png"
const PARK := "res://assets/hull/moored.png"
const PARK_SIZE := Vector2(598,240)
const ORIGIN := Vector2(-168,114)
const FOOTPRINT := Rect2(-168,114,1088,434)
const WINDOWS := [Vector2(246,183), Vector2(504,183), Vector2(782,183),
		Vector2(246,303), Vector2(504,303), Vector2(782,303)]
const BELTS := [133, 720]
const HUBS := [34,96,158,220]
const TRACK_PITCH := (372.0 + TAU * 29.0) / 44.0
const TRACK_RUN := 186.0
const IDLER := 29.0
const TRACK_ARC := PI * IDLER

# Avoid shading transparent centres on the software renderer. These
# windows contain no pixels above alpha 0. All slice origins are relative
# to the cropped master in regions.gd, never to screen coordinates.
const SKINS := {
	"common": [Rect2(0,0,1083,70),Rect2(0,70,125,196),Rect2(906,70,177,196),Rect2(0,266,1083,65)],
	"railing": [Rect2(0,0,18,70),Rect2(0,70,758,36)]
}

static func part(c: CanvasItem, key: String, at: Vector2, color := Color.WHITE, scale := 1.0) -> void:
	var cut: Array = Atlas.CUT[key]
	var source: Rect2 = cut[0]
	var pivot: Vector2 = cut[1]
	var tex := GameData.tex(PLATE)
	if SKINS.has(key):
		for rect: Rect2 in SKINS[key]:
			c.draw_texture_rect_region(tex, Rect2(at+(pivot+rect.position)*scale,rect.size*scale),
					Rect2(source.position+rect.position,rect.size),color)
		return
	c.draw_texture_rect_region(tex, Rect2(at + pivot * scale, source.size * scale), source, color)

static func sprite(c: CanvasItem, key: String, box: Rect2, size: Vector2, color := Color.WHITE) -> void:
	var cut: Array = Atlas.CUT[key]
	var source: Rect2 = cut[0]
	var pivot: Vector2 = cut[1]
	var scale := box.size / size
	c.draw_texture_rect_region(GameData.tex(PLATE), Rect2(box.position + pivot * scale, source.size * scale), source, color)

static func armored(base, preview := "") -> bool:
	if preview == "plate":
		return true
	if base == null:
		return false
	if str(base.vehicle_loadout.get("armor", "none")) in ["plate","composite"]:
		return true
	return base.game != null and not base.game.get_meta("quarry_armor_trial", false) and base.game.director != null and base.game.director.distance >= ExteriorDB.STAGE_LATE

## The angled exterior at the waterwheel port. Centered horizontally, bottom
## aligned. Same plane extraction as the field silhouette, with a live flag.
static func draw_parked(c: CanvasItem, base, box: Rect2, t: float) -> void:
	var k := minf(box.size.x / PARK_SIZE.x, box.size.y / PARK_SIZE.y)
	if k <= 0.0:
		return
	var offset := (box.get_center() + Vector2(-PARK_SIZE.x * 0.5 * k, box.size.y * 0.5 - PARK_SIZE.y * k)).round()
	var dst := Rect2(offset, PARK_SIZE * k)
	c.draw_texture_rect(GameData.tex(PARK), dst, false)
	if armored(base):
		part(c, "moored_plate", offset, Color.WHITE, k)
	part(c, "idle_%02d" % (floori(t * 9.5) % 16), offset + Vector2(3,16) * k, Color.WHITE, k * 0.5)
	if base != null and base.has_fuel():
		for n in 4:
			var phase := fposmod(t * 0.59 + n * 0.25, 1.0)
			var x := 26.0 + (n%2) * 12.0 - phase * 14.0 + 3.0 * sin(t * 2.3 - phase * 4.0)
			var pos := offset + Vector2(x, 43.0 - phase * 25.0) * k
			var s := (0.13 + phase * 0.35) * k
			part(c, "dust_0", pos - Vector2(28,22) * s, Color(1, 1, 1, (1.0 - phase) * 0.32), s)


const Galley := preload("res://scripts/galley/rooms.gd")
const BAY_SIZE := Vector2(256,112)
const Fire := Color("ffb33c")
const Trouble := Color("ff6a3a")
const Restored := Color("7af4b3")

## The body never has a separate, floating offset from its axle grounds.
## Draw review uses a frozen odometer and no transient breakdown or fuel hue.
static func vehicle(c: CanvasItem, base, outside: bool, preview := "") -> void:
	var anim = base.voyage_gear
	var sample := not preview.is_empty()
	var anchor: Vector2 = ORIGIN if sample else ORIGIN + base.body_offset()
	var elapsed: float = 0.0 if sample else anim.clock
	var hot := working_slots(base) if outside and not sample else 0
	part(c, "track_shadow", ORIGIN + Vector2(8,419))
	if not sample:
		_particles(c, anim, trailer_contact(base))
	var watch = base.game.get_meta("voyage_watch") if not sample and base.game.has_meta("voyage_watch") else null
	var issue: bool = watch != null and not watch.phase.is_empty()
	if outside:
		_exterior(c, base, anchor, elapsed, hot)
	else:
		part(c, "skeleton", anchor)
		var offset: Vector2 = anchor - ORIGIN
		for slot in Rooms.SLOT_ORDER:
			var room: String = base.game.room_layout.get(slot,"empty")
			var panel := Rooms.overlay_rect(slot)
			panel.position += offset
			if room in ["mess","workshop"]:
				Galley.draw_room(c, base, slot, room, panel, elapsed)
			else:
				sprite(c, "wall_" + room, panel, BAY_SIZE)
				match room:
					"engine":
						_boiler(c, base, panel, elapsed, watch if issue and watch.kind == "engine" else null)
					"bedroom":
						for i in base.built.get("bed",[]):
							part(c, "bunk", base.bed_point(i) + offset - Vector2(30,42))
					"infirmary":
						part(c, "cot", Rooms.floor_pos(slot,30.0) + offset - Vector2(51,50))
					"storage":
						_stores(c, base, panel)
			_completion(c, base, slot, panel)
		part(c, "sills", anchor)
	part(c, "common", anchor)
	if not outside:
		_sill(c,anchor)
	_roof(c, base, anchor, outside, sample, hot)
	if outside:
		_fittings(c,base,anchor,preview)
	_tracks(c, base, sample)
	# While the crew is still boarding, their path follows this ramp.
	if not sample and (not Lane.active(base.game) or str(base.game.world.phase)=="departing"):
		part(c, "ramp", GameData.RAMP_TOP - Vector2(1,4))
	if issue:
		_breakdown(c, watch, outside, anchor - ORIGIN, elapsed)

## The lower door is beside the front wheel arch. In section, the raised
## ivory guard is behind the crew. Show a continuous floor through the door.
static func _sill(c: CanvasItem, at: Vector2) -> void:
	c.draw_rect(Rect2(at+Vector2(894,343),Vector2(85,21)),Color("2b1c25"))
	for i in 2:
		var corner:=at+Vector2(896,346+i*6)
		c.draw_rect(Rect2(corner,Vector2(79,5)),Color("6d4531"))
		c.draw_rect(Rect2(corner,Vector2(79,1)),Color("ba8554"))
		c.draw_rect(Rect2(corner+Vector2(23+i*31,0),Vector2(2,5)),Color("3a2426"))
	c.draw_rect(Rect2(at+Vector2(894,359),Vector2(86,6)),Color("413336"))
	c.draw_rect(Rect2(at+Vector2(894,359),Vector2(86,2)),Color("a98b6c"))
	for i in 4:
		c.draw_rect(Rect2(at+Vector2(900+i*23,362),Vector2(3,2)),Color("e4b16f"))

## A ticket, a delivery and a worker on the way are not a lit stove.
## Scope to the worker currently advancing that lane (including lane two).
## Use the same fallback as BaseProcessor.station_point for an older layout.
static func working_slots(base) -> int:
	var hot := 0
	if base.processor == null:
		return hot
	for lane in base.processor.lanes():
		if lane.current.is_empty() or lane.progress <= 0.0:
			continue
		var w = lane.worker
		if not is_instance_valid(w) or w.away or w.down or w.moving or w.pose != "work":
			continue
		if w.ai == null or w.ai.state != CharacterAI.State.PROCESS:
			continue
		var slot: String = base.room_slot("mess") if lane.current.get("id") == "cook" else ""
		if slot.is_empty():
			slot = base.room_slot("workshop")
		var index := Rooms.SLOT_ORDER.find(slot)
		if index >= 0:
			hot |= 1 << index
	return hot

static func _exterior(c: CanvasItem, base, at: Vector2, t: float, hot: int) -> void:
	for i in WINDOWS.size():
		var kind: String = base.game.room_layout.get(Rooms.SLOT_ORDER[i],"empty")
		part(c, "window_" + kind, at + WINDOWS[i] - Vector2(72,32))
	part(c, "side", at)
	for i in WINDOWS.size():
		var kind: String = base.game.room_layout.get(Rooms.SLOT_ORDER[i],"empty")
		if kind == "empty":
			continue
		var glow := 0.39 + sin(t*2.6 + i*2.1) * 0.10
		if kind == "engine" and base.has_fuel():
			glow += 0.25 + sin(t*12.0) * 0.13
		if hot & (1 << i):
			glow += 0.43 + sin(t*5.5) * 0.09 if kind == "mess" else 0.38 + sin(t*14.0) * 0.12
		part(c, "glow", at + WINDOWS[i] - Vector2(27,58), Color(1,1,1,glow))

## Two warm curls at the roof cowl. In the cutaway the steam belongs to
## the stove itself (Galley.draw_room), clear of the cabin controls.
static func _stove_steam(c: CanvasItem, mouth: Vector2, t: float, speed: float) -> void:
	for j in 2:
		for i in 5:
			var p := fposmod(t*0.87 + i*0.20 + j*0.09, 1.0)
			var x := 11.0*j - 5.5 - speed*22.0*p + sin(t*2.8 + p*7.5 + j*2.2)*(2.0 + p*3.0)
			var pos := (mouth + Vector2(x, -40.0*p)).round()
			var size := Vector2(4, 6) + Vector2.ONE*floorf(6.0*p)
			c.draw_rect(Rect2(pos, size), Color(1.0, 0.96, 0.85, 0.86*(1.0 - p*p)))

static func _roof(c: CanvasItem, base, at: Vector2, outside: bool, sample: bool, hot: int) -> void:
	var motion = base.voyage_gear
	var velocity: float = 0.0 if sample else motion.velocity
	var phase: float = 0.0 if sample else motion.tach
	var distance: float = base.game.director.distance if base.game.director != null else 0.0
	var upgraded := distance >= ExteriorDB.STAGE_MID
	part(c,"railing_back",at)
	var frame: int = 0 if sample else (floori(motion.idle_flag) % 16)
	part(c, ("flag_%02d" if velocity >= 0.35 else "idle_%02d") % frame, at + Vector2(6,5))
	var flex := roundf(velocity * sin(phase * 0.61))
	part(c, "mast_%d" % (2 if distance >= ExteriorDB.STAGE_LATE else (1 if upgraded else 0)), at + Vector2(864+flex,6))
	# Exhaust cowl belongs on the back rail. Its foot disappears *behind*
	# the folded tarps, rather than cutting across their strapping.
	for i in Rooms.SLOT_ORDER.size():
		if base.game.room_layout.get(Rooms.SLOT_ORDER[i],"") == "mess":
			if hot & (1 << i):
				_stove_steam(c, at + Vector2(WINDOWS[i].x - 2, 24), motion.clock, velocity)
			part(c, "vent", at + Vector2(WINDOWS[i].x - 24, 11))
	var boxes := int(distance >= ExteriorDB.STAGE_SMALL) + 2*int(base.has_facility("bed"))
	part(c, "crates_%d" % boxes, at + Vector2(214,9))
	part(c, "flowers", at + Vector2(726,4+flex))
	part(c, "water" if upgraded else "tarp", at + Vector2(405,32+roundf(velocity * sin(phase*0.46))))
	part(c, "tank" if distance >= ExteriorDB.STAGE_TANK else "tarp_green", at + Vector2(588,33-flex))
	if distance >= ExteriorDB.STAGE_RACK or base.has_facility("cargo_rack"):
		part(c, "locked", at + Vector2(177,65))
	if base.has_facility("storage_upgrade"):
		part(c, "crate", at + Vector2(179,36))
	part(c, "railing", at)
	if outside:
		part(c, "ivy", at + Vector2(109,60))

static func _fittings(c: CanvasItem, base, at: Vector2, preview: String) -> void:
	if base.has_facility("workbench"):
		part(c, "rack", at + Vector2(842,254))
	if base.facility_count("bed") >= 2:
		part(c, "linen", at + Vector2(158,233))
	for i in Rooms.SLOT_ORDER.size():
		var room: String = base.game.room_layout.get(Rooms.SLOT_ORDER[i],"")
		if room == "infirmary":
			part(c, "clinic", at + WINDOWS[i] + Vector2(60,17))
	if armored(base,preview):
		var composite: bool = preview != "plate" and base.vehicle_loadout.get("armor")=="composite"
		part(c,"plate",at,Color("9ddbed") if composite else Color.WHITE)
	if not base.room_slot("engine").is_empty():
		part(c, "fuel", base.engine_point() + (at-ORIGIN) - Vector2(24,37))

static func _tracks(c: CanvasItem, base, sample: bool) -> void:
	var anim = base.voyage_gear
	var d: float = 0.0 if sample else anim.rolling
	var link_frame := floori(d * 12.0 / TRACK_PITCH)
	var belt := "belt_%02d" % (link_frame % 12)
	var wheel_frame := floori(d * 48.0 / (TAU * 27.0))
	# Two service pins are deliberately different. A full chain lasts longer
	# than one shoe pitch so low frame rates still show the travel direction.
	var front_pin := link_position((link_frame % 528) * TRACK_PITCH / 12.0)
	var back_pin := Vector2(254,68) - front_pin
	for x in BELTS:
		var pitch: float = 0.0 if sample else roundf(sin(d * 0.039 + x)*anim.velocity*1.2)
		part(c, "links", ORIGIN + Vector2(x+16,374+pitch))
		part(c, belt, ORIGIN + Vector2(x,366))
		var axle := ORIGIN + Vector2(x,366)
		for pin in [front_pin, back_pin]:
			var p: Vector2 = axle + pin
			c.draw_rect(Rect2(p-Vector2(3,2),Vector2(6,5)),Color("45241d"))
			c.draw_rect(Rect2(p-Vector2(2,2),Vector2(4,3)),Color("ffb84a"))
			c.draw_rect(Rect2(p-Vector2(1,2),Vector2(2,1)),Color("fff2a6"))
		for u in HUBS:
			var wheel := "wheel_%02d" % ((wheel_frame + u + x) % 48)
			part(c, wheel, ORIGIN + Vector2(x+u-28,372))

## Same one-dimensional travel path as traction.py. Pin centers are never
## below the contact surface. The chassis may bob independently above them.
static func link_position(travel: float) -> Vector2:
	var s := fposmod(travel, 2.0 * (TRACK_RUN + TRACK_ARC))
	if s <= TRACK_RUN:
		return Vector2(34 + s,5).round()
	s -= TRACK_RUN
	if s <= TRACK_ARC:
		return Vector2(220 + IDLER*sin(s/IDLER),34 - IDLER*cos(s/IDLER)).round()
	s -= TRACK_ARC
	if s <= TRACK_RUN:
		return Vector2(220 - s,63).round()
	s -= TRACK_RUN
	return Vector2(34 - IDLER*sin(s/IDLER),34 + IDLER*cos(s/IDLER)).round()

static func trailer_contact(base) -> Vector2:
	if not VehicleLoadout.towing(base.vehicle_loadout) or not Lane.active(base.game):
		return Vector2.INF
	var tow: Dictionary = base.tow_road_geometry()
	var left_hub: float = float(tow.left) + int(TowArt.AXLES[0]) * float(tow.trailer_width) / TowArt.PANEL.get_width()
	return Vector2(left_hub, tow.axle.y + TowArt.RADIUS)

static func _tail_dust(c: CanvasItem, contact: Vector2, grain: Dictionary, p: float) -> void:
	# Keep the puff aft of the last tyre and off the hitch. A shorter,
	# lower wake than the tracks gives these small wheels their own weight.
	var drift: Vector2 = grain.drift * grain.elapsed
	var opacity := 1.0 - smoothstep(0.22, 0.83, p)
	var center := contact + Vector2(drift.x*0.90 - 16.0, minf(0.0, drift.y*0.55) - 5.0 - 8.0*p)
	var size: float = grain.size * (0.55 + 1.40*p)
	var corner := (center - Vector2(34,23) * size).round()
	part(c, "dust_1", corner + Vector2(2,4), Color(0.70,0.48,0.32,0.64*opacity), size)
	part(c, "dust_1", corner, Color(1,1,1,0.88*opacity), size)
	if p < 0.45:
		var fleck := (contact + Vector2(drift.x - 12.0, -2.0 - 10.0*sin(p*6.8))).round()
		c.draw_rect(Rect2(fleck, Vector2(5,3)), Color(0.46,0.25,0.15,opacity))
		c.draw_rect(Rect2(fleck + Vector2(-4,3), Vector2(3,2)), Color(1,0.92,0.68,opacity))

static func _particles(c: CanvasItem, motion, tail: Vector2) -> void:
	if tail.is_finite() and (c.get_global_transform_with_canvas() * tail).x < -24.0:
		tail = Vector2.INF
	for grain in motion.grains:
		var p: float = grain.elapsed / grain.life
		var alpha := clampf((1.0-p*p)*1.04,0.0,1.0)
		var s: float = grain.size * (0.77 + p * 1.52)
		var at: Vector2 = (ORIGIN + grain.at - Vector2(34,31) * s).round()
		if grain.smoke:
			part(c, "dust_0", at, Color(0.9,0.96,1.0,alpha), s)
			continue
		if tail.is_finite() and grain.tail and p < 0.83:
			_tail_dust(c, tail, grain, p)
		# Cast a short umber wake and a few heavier grit flecks under the
		# pale dust. In bright midday views the road and plume are near-white.
		part(c, "dust_1", at+Vector2(2,5),Color(0.76,0.54,0.42,alpha*0.69),s)
		part(c, "dust_1", at, Color(1,1,1,alpha), s)
		if p<0.65:
			var under: Vector2 = ORIGIN+Vector2(grain.at.x+5,427-8*sin(p*5.0))
			c.draw_rect(Rect2(under.round(),Vector2(5,2)),Color(0.39,0.21,0.15,alpha))
			c.draw_rect(Rect2((under+Vector2(-5,4)).round(),Vector2(3,2)),Color(1,0.92,0.63,alpha))

## Show the stored supplies, not deployed gear, carried boxes or the crafting
## station's stock. Empty shelves really do empty. Precise counts live in UI.
static func _stores(c: CanvasItem, base, r: Rect2) -> void:
	var load_kg: int = base.storage.set_weight(base.storage.inventory.counts)
	var fullness := float(load_kg) / maxi(1,base.storage.max_weight())
	var scale := r.size / BAY_SIZE
	if base.storage.count_of(GameData.Item.FOOD) > 0:
		part(c, "sack", r.position + Vector2(13,80)*scale)
	if base.storage.count_of(GameData.Item.WOOD) > 0:
		part(c, "logs", r.position + Vector2(64,20)*scale,Color.WHITE,0.92)
	if load_kg > 0:
		part(c, "crate", r.position + Vector2(65,50)*scale)
	for i in 4:
		if fullness < [0.10,0.25,0.50,0.80][i]:
			break
		var spot: Vector2 = [Vector2(110,50),Vector2(110,20),Vector2(147,50),Vector2(150,81)][i]
		part(c, "crate", r.position + spot * scale, Color.WHITE, 0.92)
	for i in base.built.get("cargo_rack",[]):
		part(c, "locked", r.position + Vector2(134+i*36,83)*scale, Color.WHITE, 0.84)
	if base.has_facility("storage_upgrade"):
		part(c,"locked",r.position+Vector2(144,21)*scale,Color.WHITE,0.84)

static func _boiler(c: CanvasItem, base, r: Rect2, t: float, watch) -> void:
	var scale := r.size / BAY_SIZE
	var working: bool = watch != null and watch.phase != "clear"
	var opening: float = watch.progress if watch != null else 0.0
	var drive: float = base.voyage_gear.velocity
	var phase: float = base.voyage_gear.tach
	var fire := "fire_%d" % (floori(phase*1.6) % 8) if base.has_fuel() else "cold"
	sprite(c, fire, Rect2(r.position + Vector2(48,50)*scale, Vector2(60,36)*scale), Vector2(60,36))
	if base.has_fuel():
		part(c, "glow", r.position + Vector2(30,25)*scale,Color(1,1,1,0.31+0.11*sin(phase)))
	var valve: Vector2 = base.engine_point() + r.position - Rooms.overlay_rect(base.room_slot("engine")).position
	part(c,"valve_%02d" % (floori(opening*48) % 24),valve-Vector2(19,51))
	for i in 2:
		var point := r.position + (Vector2(143,30) if i == 0 else Vector2(181,35)) * scale
		var ratio: float = clampf(base.fuel / GameData.FUEL_CAP,0.0,1.0) if i == 1 else clampf(0.28+drive*0.26+sin(t*8.0)*0.025,0.0,0.75)
		if i == 0 and working:
			ratio = 0.97 - opening*0.5
		c.draw_line(point, point+Vector2.from_angle(-PI+ratio*PI)*(10.0-i*2.0),Trouble if working and i==0 else Color("3e1826"),2.0)
	var piston := roundf(68 + sin(phase) * (5.0 + drive*4.0))
	c.draw_rect(Rect2((r.position + Vector2(196,piston) * scale).round(),Vector2(9,11)),Color("d4954a"))
	c.draw_rect(Rect2((r.position + Vector2(196,piston) * scale).round(),Vector2(9,2)),Color("fff0ad"))

static func _completion(c: CanvasItem, base, slot: String, panel: Rect2) -> void:
	var age := Time.get_ticks_msec() - int(base.room_built_at.get(slot,-99999))
	if age <= 1200:
		part(c,"glow",panel.get_center()-Vector2(46,45),Color(1,1,1,1.0-age/1200.0))
	if base.built_at.is_empty():
		return
	for key in base.built_at:
		age = Time.get_ticks_msec() - int(base.built_at[key])
		if age > 1450:
			continue
		var fields: PackedStringArray = str(key).split(":")
		if fields.size()!=2 or base.room_slot(FacilityDB.room_of(fields[0])) != slot:
			continue
		var spots: Array = base.facility_spots(fields[0])
		var i := int(fields[1])
		if i < 0 or i >= spots.size():
			continue
		var p: Vector2 = spots[i] - Vector2(0,42+age*0.014)
		part(c,"glow",p-Vector2(46,45),Color(1,1,1,1.0-age/1450.0))
		GameData.draw_text(c,p,"完成！",17,Color("fff1af"),90.0)

static func _breakdown(c: CanvasItem, watch, outside: bool, offset: Vector2, t: float) -> void:
	var deck: Vector2 = watch.point() + offset
	var slot: String = watch.room_slot()
	var machine := deck - Vector2(0,32)
	var lamp := deck - Vector2(0,89)
	if watch.kind == "engine" and not slot.is_empty():
		# Keep the pressure and fuel gauges visible during an overheat.
		lamp += Vector2(-48,3)
	var fixed: bool = watch.phase == "clear"
	var risk: bool = watch.phase == "fault"
	if outside and not slot.is_empty():
		var i := Rooms.SLOT_ORDER.find(slot)
		if i >= 0:
			var glass: Vector2 = ORIGIN + WINDOWS[i] + offset
			lamp = glass - Vector2(25,0)
			machine = glass + Vector2(43,24)
	var tint := Restored if fixed else (Trouble if risk else Fire)
	var pulse := 0.95 if fixed else 0.74 + 0.24 * sin(t*7.8)
	part(c,"glow",lamp-Vector2(46,45),Color(tint.r,tint.g,tint.b,pulse))
	# A small lamp gets lost against warm windows when the road camera is
	# pulled back. Keep its center anchored to the room, even while zooming.
	var s := clampf(0.82/maxf(0.10,c.get_canvas_transform().x.length()),1.0,1.85)
	c.draw_set_transform(lamp.round(),0.0,Vector2.ONE*s)
	_signal(c,Vector2.ZERO,fixed,risk,pulse)
	c.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	if fixed:
		return
	if watch.kind == "engine":
		if slot.is_empty() and not outside:
			part(c,"valve_%02d" % (floori(watch.progress*48.0) % 24),machine-Vector2(19,19))
		var remaining: float = 1.0 - watch.progress * 0.55
		var start := machine - Vector2(8,14)
		for j in (7 if risk else 3):
			var u := fposmod(t*1.4+j*0.143,1.0)
			var size: float = (0.13+u*0.54)*remaining
			var plume := start - Vector2(13*u+5.0*sin(t*7.0+j),u*52.0)
			var p := (plume-Vector2(34,22)*size).round()
			part(c,"dust_2",p,Color(1,1,1,(1-u)*0.87),size)
		if risk:
			for j in 3:
				var u := fposmod(t*3.1+j*0.33,1.0)
				var reach := Vector2(-12.0+7*j,-29)*remaining
				c.draw_line((start+reach*u*0.42).round(),(start+reach*u).round(),Color(0.89,0.98,1,1-u),2.0)
	else:
		if not outside:
			c.draw_circle(machine,7,Color("211423"))
			c.draw_circle(machine,5,Color("cab791"))
			c.draw_line(machine+Vector2(-3,2),machine+Vector2(3,-2),Color("4b3620"),2)
		if risk:
			for j in 7:
				var u := fposmod(t*3.3+j*0.225,1.0)
				var v := Vector2.from_angle(-2.8+j*0.36)*46.0
				var tip := machine + v*u + Vector2(0,28*u*u)
				c.draw_line(tip,tip-v*0.18,Color(1,0.47,0.08,1-u*0.75),3.0)
				c.draw_rect(Rect2(tip.round()-Vector2.ONE,Vector2(2,3)),Color(1.0,1.0,0.73,1-u*0.73))

## Distinct warning / breakdown / recovery silhouettes. The center mark
## stays opaque and legible throughout the outer lamp's pulse.
static func _signal(c: CanvasItem, p: Vector2, fixed: bool, risk: bool, pulse: float) -> void:
	var ink := Color("281c26")
	if fixed:
		c.draw_circle(p,13,ink)
		c.draw_circle(p,10,Restored)
		c.draw_polyline(PackedVector2Array([p+Vector2(-6,0),p+Vector2(-2,4),p+Vector2(6,-5)]),ink,3.0)
		return
	if risk:
		for r in [17,14,10]:
			var pos := PackedVector2Array([p+Vector2(-r,r*0.7),p+Vector2(0,-r),p+Vector2(r,r*0.7)])
			c.draw_colored_polygon(pos,ink if r==17 else (Color("fb5524") if r==14 else Color("fff595")))
	else:
		c.draw_circle(p,12,ink)
		c.draw_circle(p,9,Fire)
	for d in [-1,1]:
		c.draw_line(p+Vector2(d*14,-6),p+Vector2(d*19,-10),Color(1,0.93,0.61,pulse),2.5)
	c.draw_rect(Rect2(p-Vector2(1.5,6),Vector2(3,7)),ink)
	c.draw_rect(Rect2(p+Vector2(-1.5,3),Vector2(3,3)),ink)
