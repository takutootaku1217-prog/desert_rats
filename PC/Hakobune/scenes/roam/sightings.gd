extends RefCounted
## The map book stores what the expedition learned, never live IDs, coordinates
## or population counts. A replacement animal has to be studied in its own right.
const Ecology = preload("jade_ecology.gd")
const Sites = preload("passes.gd")
const LIMIT := (1<<16)-1
const STUDIED := 1
const RARE := 2
const STRIPE := 4
const JOINED := 8
# Species -> [visited districts, knowledge, districts with unusual markings].
var entries:Dictionary={}
# No home, live position or animal ID in a clue. A track need not be from
# a species we have seen. Store compact historical observations separately.
const TRACES=preload("traces.gd")
const MAX_NOTES:=5
var clues:Array=[]
var _records:Array=[]

static func valid_clues(value)->bool:
	if not value is Array or value.size()>MAX_NOTES:return false
	var seen:=[]
	for r in value:
		if not r is Array or r.size()!=3 or seen.has(r):return false
		for v in r:
			if not v is int or v<0:return false
		if r[0]>=Sites.NAMES.size() or r[1]>=TRACES.DETAILS.size() or r[2]>=TRACES.COMPASS.size():return false
		seen.append(r)
	return true

func _add(row:Array):
	_records.erase(row)
	_records.push_front(row.duplicate())
	if _records.size()>MAX_NOTES:_records.pop_back()
	clues.clear()
	for r in _records:
		clues.append([Sites.NAMES[r[0]],TRACES.describe(r[1],r[2])])

func remember(place:String,mark:Dictionary,rare:bool)->bool:
	# Revisit the same district without announcing the same hint as new.
	# A changed direction, different marking or forgotten clue still counts.
	var index:=Sites.NAMES.find(place)
	if index<0:return true
	var row:=[index,TRACES.feature(mark,rare),TRACES.heading(mark)]
	if _records.has(row):return false
	_add(row)
	return true

func trace_data()->Array:
	return _records.duplicate(true)

static func valid(value)->bool:
	if not value is Dictionary:return false
	for kind in value:
		if kind not in Ecology.SPECIES:return false
		var row=value[kind]
		if not row is Array or row.size()!=3:return false
		for v in row:
			if not v is int or v<0 or v>LIMIT:return false
		if row[1]>15 or row[2]&~row[0]:return false
		if row[1]&STRIPE and kind!="bug":return false
		if row[1]&JOINED and kind not in ["bug","neck"]:return false
		if row[2] and (row[1]&(STRIPE|RARE))==0:return false
	return true

func restore(data:Dictionary,mobs:Array):
	entries.clear()
	_records.clear()
	clues.clear()
	if data.has("clues") and valid_clues(data.clues):
		for j in range(data.clues.size()-1,-1,-1):_add(data.clues[j])
	if data.has("journal") and valid(data.journal):entries=data.journal.duplicate(true)
	# A v1 snapshot remembers the animal, not where the crew first saw it.
	# Do not use its home or current position to fill that gap.
	for animal in mobs:
		if animal.known or animal.tamed:note(animal,"")

func note(animal:Dictionary,place:String)->void:
	var kind:String=animal.kind
	var row:Array=entries.get(kind,[0,0,0])
	var index:int=Sites.NAMES.find(place)
	var district:=1<<index if index>=0 else 0
	row[0]|=district
	if animal.studied:row[1]|=STUDIED
	if animal.tamed:row[1]|=JOINED
	if animal.rare:
		row[1]|=RARE
		row[2]|=district
	elif animal.seam:
		row[1]|=STRIPE
		row[2]|=district
	entries[kind]=row
