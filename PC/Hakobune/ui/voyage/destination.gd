extends RefCounted
## The target is the next planned stop. A through journey can span
## several roads. A reversal still points at the old end until the turn
## animation finishes, so use the previous origin in that phase.
const LABELS = {
	"a_start":"はじまりの街","b_forest":"森の廃工場",
	"c_quarry":"4つの採集地","d_yard":"旧給油所","next_greenway":"旧緑道",
}

static func stop_on_route(first:String,remaining:Array,stops:Array,each:bool)->String:
	if remaining.is_empty() or each or remaining[0]!=first:return first
	for id in remaining:
		if not id is String or not WorldMapDB.FIRST_REGION_A_REGIONS.has(id):return first
		if id in stops:return id
	return str(remaining.back())

static func from_game(g)->String:
	if g.world.phase=="turning":return g.world.origin
	if g.world.phase=="stopped":return g.world.region
	return stop_on_route(g.world.destination,g.journey.remaining,g.journey.stops,g.journey.confirm_each)

## Before validation, summary text may be reading an old or broken record.
## Do not access game nodes or assign any of the data here.
static func from_save(first:String,data:Dictionary)->String:
	if data.world.get("phase")=="turning":
		var place=data.world.get("origin")
		return place if place is String and LABELS.has(place) else first
	var j=data.get("journey")
	if not j is Dictionary or not j.get("remaining") is Array or not j.get("stops") is Array or not j.get("confirm_each") is bool:return first
	return stop_on_route(first,j.remaining,j.stops,j.confirm_each)
