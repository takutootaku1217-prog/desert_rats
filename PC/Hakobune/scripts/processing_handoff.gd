extends RefCounted
## The order owns its port. The worker, queue, output tray and warehouse pass
## the same unit ID along with its real material or product.
signal delivered(recipe_id: String, quantity: int)

const PORTS := ["original", "warehouse"]
const EVENTS := ["accepted", "materials", "started", "finished", "stored"]
var selected_port := "original"
var clock := 0.0
var next_id := 1
var records := {}


func select_port(port: String) -> bool:
	if port not in PORTS: return false
	selected_port = port
	return true


## A refill is not a queued player order. Give it a receipt only once
## ingredients reach the actual station. A cancelled errand creates no row.
func receive_delivery(recipe: Dictionary, at: Vector2) -> void:
	if recipe.has("handoff_id") or recipe.has("upgrade") or recipe.has("build"): return
	var refill: bool = recipe.get("automatic",false)
	if not refill and not recipe.has("component_for") and not recipe.get("player_order",false): return
	var arrived: Array = []
	enqueue(arrived, recipe, 1, "original" if refill else "warehouse")
	copy_binding(arrived[0], recipe)
	records[recipe.handoff_id]["automatic"] = refill
	materials(recipe, at)

func enqueue(queue: Array, recipe: Dictionary, units: int, port: String = "") -> void:
	if port not in PORTS: port = selected_port
	# Two clicks can share a clock tick while the order screen is paused.
	var ticket:=next_id
	for i in units:
		var id := next_id
		next_id += 1
		records[id] = {
			"ticket":ticket, "recipe":recipe.id, "port":port, "quantity":int(recipe.n), "received":0,
			"accepted":clock, "materials":-1.0, "started":-1.0, "finished":-1.0, "stored":-1.0,
			"inbound_point":Vector2.ZERO, "outbound_point":Vector2.ZERO,
			"material_walk":0.0, "product_walk":0.0, "active_work":0.0, "cancelled":false,
		}
		queue.append({"id":recipe.id, "n":1, "batch":units > 1, "handoff_id":id, "handoff_port":port})


func copy_binding(source: Dictionary, target: Dictionary) -> void:
	if source.has("handoff_id"):
		target["handoff_id"] = source.handoff_id
		target["handoff_port"] = source.handoff_port


func cancel(unit: Dictionary) -> void:
	if records.has(unit.get("handoff_id", 0)):
		records[unit.handoff_id].cancelled = true


func materials(unit: Dictionary, at: Vector2) -> void:
	if not records.has(unit.get("handoff_id", 0)): return
	var row: Dictionary = records[unit.handoff_id]
	row.materials = clock
	row.inbound_point = at


func work(unit: Dictionary, delta: float) -> void:
	if not records.has(unit.get("handoff_id", 0)): return
	var row: Dictionary = records[unit.handoff_id]
	if row.started < 0.0: row.started = maxf(row.materials, clock - delta)
	row.active_work += delta


func finish(unit: Dictionary) -> void:
	if records.has(unit.get("handoff_id", 0)):
		records[unit.handoff_id].finished = clock


func walk(ids: Array, field: String, distance: float) -> void:
	var counted := {}
	for id in ids:
		if records.has(id) and not counted.has(id):
			records[id][field] += distance
			counted[id] = true


func pickup(ids: Array, at: Vector2) -> void:
	for id in ids:
		if records.has(id): records[id].outbound_point = at


func receipt(ids: Array) -> void:
	for id in ids:
		if not records.has(id): continue
		var row: Dictionary = records[id]
		if row.cancelled or row.received>=row.quantity:continue
		row.received += 1
		if row.received == row.quantity:
			row.stored = clock
			delivered.emit(row.recipe, row.quantity)


## A quantity picker emits one ledger row per operation. When several were
## accepted in the same action, show their combined receipt. Older records
## lack a ticket and fall back to same tick, recipe and counter.
func receipt_summary(id:int)->Dictionary:
	if not records.has(id):return {}
	var anchor:Dictionary=records[id]
	var first:=id
	while records.has(first-1) and _together(records[first-1],anchor):first-=1
	var cursor:=first
	var received:=0
	var quantity:=0
	var cancelled:=0
	var finished_at:=-1.0
	var pending:=0
	var live:=id
	var priority:=-1
	while records.has(cursor) and _together(records[cursor],anchor):
		var r:Dictionary=records[cursor]
		if r.cancelled:
			cancelled+=r.quantity
		else:
			received+=r.received
			quantity+=r.quantity
			if r.stored<0:pending+=1
			var score:=0 if r.stored>=0 else (4 if r.finished>=0 else 3 if r.started>=0 else 2 if r.materials>=0 else 1)
			if score>priority or (score==0 and priority==0 and r.stored>finished_at):
				live=cursor
				priority=score
			finished_at=maxf(finished_at,r.stored)
		cursor+=1
	return {"units":cursor-first,"focus":live,"received":received,"quantity":quantity,
		"cancelled":cancelled,"pending":pending,"duration":finished_at-anchor.accepted if finished_at>=0 and pending==0 else -1.0}

func _together(a:Dictionary,b:Dictionary)->bool:
	return a.get("ticket",0)==b.get("ticket",0) and a.recipe==b.recipe and a.port==b.port and a.accepted==b.accepted

func save_data() -> Dictionary:
	return {"selected_port":selected_port, "clock":clock, "next_id":next_id, "records":records.duplicate(true)}


func valid_data(data) -> bool:
	if not data is Dictionary or data.get("selected_port") not in PORTS or not data.get("next_id") is int or data.next_id < 1: return false
	if not _number(data.get("clock")) or data.clock < 0 or not data.get("records") is Dictionary: return false
	for id in data.records:
		var row = data.records[id]
		if not id is int or id < 1 or id >= data.next_id or not row is Dictionary: return false
		if row.has("ticket") and (not row.ticket is int or row.ticket<1 or row.ticket>id):return false
		if not row.get("automatic", false) is bool:return false
		if row.get("port") not in PORTS or not row.get("recipe") is String or GameData.recipe_by_id(row.recipe).is_empty(): return false
		if not row.get("quantity") is int or row.quantity <= 0 or not row.get("received") is int or row.received < 0 or row.received > row.quantity: return false
		if row.quantity != GameData.recipe_by_id(row.recipe).n or not row.get("cancelled") is bool: return false
		for key in ["inbound_point", "outbound_point"]:
			if not row.get(key) is Vector2 or not row[key].is_finite(): return false
		for key in ["material_walk", "product_walk", "active_work"]:
			if not _number(row.get(key)) or row[key] < 0: return false
		var previous := -1.0
		var pending := false
		for key in EVENTS:
			var moment = row.get(key)
			if not _number(moment): return false
			if moment == -1 and key != "accepted": pending = true
			elif pending or moment < maxf(0.0, previous) or moment > data.clock: return false
			previous = moment
		if (row.stored >= 0) != (row.received == row.quantity): return false
	return true


func restore_data(data: Dictionary) -> void:
	selected_port = data.selected_port
	clock = data.clock
	next_id = data.next_id
	records = data.records.duplicate(true)


func _number(value) -> bool:
	return (value is float or value is int) and is_finite(float(value))


## The normal save owns item quantities. This trial's small sidecar owns order
## identities only. Cross-check both before mutating either on load.
func valid_bindings(d: Dictionary, extra: Dictionary) -> bool:
	var ledger: Dictionary = extra.handoff.records
	var units := {}
	var products := {}
	var pending: Array = d.main.get("craft_queue", []) + d.get("production", {}).get("orders", [])
	for q in pending:
		if not q.get("paused", false) is bool: return false
		if not _bind_order(q, ledger, units, "pending"): return false
	var slots := [d.processor, SaveGame.extra_data(d)]
	for i in slots.size():
		var slot: Dictionary = slots[i]
		for recipe in slot.orders:
			if not _bind_order(recipe, ledger, units, "station"): return false
		if not _bind_order(slot.current, ledger, units, "current"): return false
		var ids: Array = extra.output[i]
		if ids.size() != slot.output.size(): return false
		for j in ids.size():
			if not _bind_product(ids[j], slot.output[j], ledger, products): return false
	for i in d.crew.size():
		var ai: Dictionary = d.crew[i].ai
		if ai.state in [CharacterAI.State.HAUL_TAKE, CharacterAI.State.HAUL_MOVE]:
			if not _bind_order(ai.haul_recipe, ledger, units, "inbound"): return false
		var ids: Array = extra.carried[i]
		if ids.is_empty(): continue  # Ordinary goods have no receipt IDs.
		var worker: Dictionary = d.crew[i].worker
		if ids.size() != worker.carry_n or worker.carry_source != Inventory.SOURCE_PROCESSING: return false
		for id in ids:
			if not _bind_product(id, worker.carrying, ledger, products): return false
	for id in ledger:
		var row: Dictionary = ledger[id]
		if row.cancelled:
			if row.started >= 0 or row.finished >= 0 or row.received > 0: return false
		elif row.finished < 0:
			if not units.has(id): return false
		elif int(products.get(id, 0)) + row.received != row.quantity:
			return false
	return true


func _bind_order(unit: Dictionary, ledger: Dictionary, units: Dictionary, stage: String) -> bool:
	if not unit.has("handoff_id"):
		return not unit.has("handoff_port") and not unit.has("handoff_workshop")
	var id = unit.handoff_id
	if not id is int or not ledger.has(id) or units.has(id): return false
	var row: Dictionary = ledger[id]
	if not unit.get("automatic",false) is bool or row.get("automatic",false)!=unit.get("automatic",false):return false
	if row.cancelled or row.finished >= 0 or row.port != unit.get("handoff_port") or row.recipe != unit.get("id"): return false
	if unit.has("handoff_workshop") and (unit.handoff_workshop != true or row.port != "warehouse"): return false
	if stage == "pending" and unit.n != 1: return false
	if stage in ["pending", "inbound"] and row.materials >= 0: return false
	if stage in ["station", "current"] and row.materials < 0: return false
	if stage != "current" and row.started >= 0: return false
	units[id] = true
	return true


func _bind_product(id: int, item: int, ledger: Dictionary, products: Dictionary) -> bool:
	if id == 0: return true
	if not ledger.has(id): return false
	var row: Dictionary = ledger[id]
	if row.cancelled or row.finished < 0 or GameData.recipe_by_id(row.recipe).out != item: return false
	products[id] = int(products.get(id, 0)) + 1
	return true
