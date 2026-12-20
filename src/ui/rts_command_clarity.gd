extends RefCounted
## Read-only state summaries and short-lived command receipts for the RTS HUD.
const FLAG := "--rts-command-clarity"
const SHOW_MS := 2700
const ENDPOINT_LIMIT := 12
const STATES := ["In building", "Waiting", "Moving", "Holding"]
var selection_key := ""
var expires_at := 0
var receipt_line := ""
var destinations := PackedVector3Array()
var partial := false

static func key(units: Array) -> String:
	var ids := PackedStringArray()
	for unit in units:
		if is_instance_valid(unit) and unit.deployed():
			ids.append(str(unit.get_instance_id()))
	return ",".join(ids)

static func unit_state(unit) -> int:
	if unit.seated:
		return 0
	if unit.stuck_seconds>1. or (not unit.auto_route.is_empty() and unit.auto_route.reason not in ["active","nearby"]):
		return 1
	return 2 if unit.path_index<unit.path.size() else 3

static func selection_line(units: Array) -> String:
	var counts := [0,0,0,0]
	var empty := 0
	for unit in units:
		if is_instance_valid(unit) and unit.deployed():
			counts[unit_state(unit)] += 1
			if unit.team==0:
				var ammo: Array = unit.kit.rounds()
				if ammo[0]==0 and ammo[1]==0:
					empty+=1
	var words := PackedStringArray()
	for i in [2,3,1,0]:
		if counts[i]>0:
			words.append("%d %s" % [counts[i],STATES[i].to_lower()])
	if empty>0:
		words.append("%d out of ammo" % empty)
	return "  /  ".join(words)

static func roster_hint(unit) -> String:
	var state := unit_state(unit)
	var facts: String = STATES[state]
	if state==1 and not unit.auto_route.is_empty() and unit.auto_route.reason not in ["active","nearby"]:
		var why: String = unit.auto_route.reason
		facts += " for a new route" if why in ["budget_wait","identical_route","nearby_wait"] else ": route blocked"
	elif state in [1,2] and unit.move_goal.is_finite():
		facts += " to grid %d, %d" % [unit.move_goal.x,unit.move_goal.z]
	return "%s  /  %s\nSelect this unit" % [unit.kit.spec.name,facts]

func publish(units: Array, accepted: int, rejected: int, now: int, confirmed: PackedVector3Array = PackedVector3Array()) -> void:
	clear()
	if accepted<0 or rejected<0 or accepted+rejected!=units.size() or units.is_empty():
		return
	selection_key=key(units)
	if selection_key.is_empty():
		return
	expires_at=now+SHOW_MS
	partial=rejected>0 and accepted>0
	for i in mini(mini(accepted,ENDPOINT_LIMIT),confirmed.size()):
		if confirmed[i].is_finite():
			destinations.append(confirmed[i])
	if accepted==0:
		receipt_line="No move assigned"
	elif rejected==0:
		receipt_line="Move assigned to %d" % accepted
	else:
		receipt_line="%d assigned  /  %d no new route" % [accepted,rejected]

func visible_receipt(units: Array, now: int) -> String:
	if receipt_line.is_empty():
		return ""
	if now>=expires_at or selection_key!=key(units):
		clear()
	return receipt_line

func clear() -> void:
	destinations.clear()
	partial=false
	selection_key=""
	expires_at=0
	receipt_line=""