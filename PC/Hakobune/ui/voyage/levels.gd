extends RefCounted
## Shared by repair previews, the town service desk and the road meters.
static func level_text(v:float) -> String:
	# Round normally, except where that would imply "empty", "full" or
	# "repaired" just before a real charge or condition threshold.
	var tenth:=roundf(v*10.0)/10.0
	if v>0.0 and tenth==0.0:
		if v<.0005:return "0.001未満"
		return "%.3f"%v if v<.005 else "%.2f"%v
	if v<tenth and (tenth==GameData.PART_BAD or fmod(tenth,TownDB.SERVICE_UNIT)==0.0):
		if tenth-v<.0005:return "%d未満"%tenth
		return "%.3f"%v if tenth-v<.005 else "%.2f"%v
	return "%.1f"%v

static func short(value:float) -> String:
	if value>=100.0:return "100"
	if value>0 and value<.005:return "<0.01"
	if value<100.0 and value>99.995:return "<100"
	return level_text(value)
