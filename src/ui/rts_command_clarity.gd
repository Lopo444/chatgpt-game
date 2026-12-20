extends RefCounted
## Read-only state summaries and short-lived command receipts for the RTS HUD.
const FLAG := "--rts-command-clarity"
const SHOW_MS := 2700
const ENDPOINT_LIMIT := 12
enum State { IN_BUILDING, WAIT_ROUTE, WAIT_PASSAGE, MOVING, READY, HOLDING, ABOARD }
const STATES := ["In building", "Waiting for route", "Waiting for passage", "Moving", "Route ready", "Holding", "Aboard vehicle"]
const SHORT := ["inside", "route wait", "passage wait", "moving", "ready", "holding", "aboard"]
const ORDER := [State.WAIT_PASSAGE, State.WAIT_ROUTE, State.MOVING, State.READY, State.HOLDING, State.IN_BUILDING, State.ABOARD]
var selection_key := ""
var expires_at := 0
var receipt_line := ""
var receipt_detail := ""
var destinations := PackedVector3Array()
var partial := false

static func key(units: Array) -> String:
	var ids := PackedStringArray()
	for unit in units:
		if friendly(unit):
			ids.append(str(unit.get_instance_id()))
	ids.sort()
	return ",".join(ids)

static func friendly(unit) -> bool:
	return is_instance_valid(unit) and unit.team==0 and unit.deployed()

static func unit_state(unit) -> int:
	if unit.carrier>0:
		return State.ABOARD
	if unit.seated:
		return State.IN_BUILDING
	var path_active: bool = unit.path_index<unit.path.size()
	if path_active and unit.get_meta("squad_traffic_waiting",false)==true:
		return State.WAIT_PASSAGE
	if not path_active and unit.task=="Hold" and unit.autonomy==0:
		return State.HOLDING
	if Vector2(unit.velocity.x,unit.velocity.z).length_squared()>.01:
		return State.MOVING
	var reason: String = unit.auto_route.get("reason","")
	if reason in ["goal_blocked","source_blocked","disconnected","budget_wait","nearby_wait","identical_route"] or unit.stuck_seconds>1. or unit.task=="Await Route":
		return State.WAIT_ROUTE
	return State.READY if path_active else State.HOLDING

static func ownership(unit, orders = null) -> String:
	if unit.possessed:
		return "Direct control"
	if orders and is_instance_valid(orders.actor) and orders.follow and unit.team==0 and unit.kind=="infantry" and not unit.kit.detached and unit.task!="Hold" and unit.kit.squad==orders.actor.kit.squad:
		return "Following player"
	if unit.intent.is_finite():
		return "Player order"
	return ["Manual","Assisted","Autonomous"][clampi(unit.autonomy,0,2)]

static func selection_parts(units: Array) -> PackedStringArray:
	var counts := [0,0,0,0,0,0,0]
	var empty := 0
	for unit in units:
		if friendly(unit):
			counts[unit_state(unit)] += 1
			var ammo: Array = unit.kit.rounds()
			if ammo[0]==0 and ammo[1]==0:
				empty+=1
	var words := PackedStringArray()
	for i in ORDER:
		if counts[i]>0:
			words.append("%d %s" % [counts[i],SHORT[i]])
	if empty>0:
		words.append("%d out of ammo" % empty)
	return words

static func compact_line(parts: PackedStringArray, font: Font, font_size: int, max_width: float) -> String:
	var divisor := "  /  "
	var line := divisor.join(parts)
	if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=max_width:
		return line
	for count in range(parts.size()-1,0,-1):
		var candidate := "%s%s+%d more" % [divisor.join(parts.slice(0,count)),divisor,parts.size()-count]
		if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=max_width:
			return candidate
	return parts[0] if not parts.is_empty() else ""

static func status_detail(unit) -> String:
	var state := unit_state(unit)
	var facts: String = STATES[state]
	if state==State.WAIT_ROUTE:
		match unit.auto_route.get("reason",""):
			"goal_blocked", "source_blocked", "disconnected":
				facts += ": route blocked"
			"budget_wait":
				facts += ": queued"
	elif state in [State.MOVING,State.READY] and unit.path_index<unit.path.size() and unit.move_goal.is_finite():
		facts += " to grid %d, %d" % [unit.move_goal.x,unit.move_goal.z]
	return facts

static func roster_hint(unit, orders = null) -> String:
	if not friendly(unit):
		return "Unit unavailable"
	return "%s  /  %s
%s  /  Select this unit" % [unit.kit.spec.name,ownership(unit,orders),status_detail(unit)]

func publish(units: Array, accepted: int, rejected: int, now: int, confirmed: PackedVector3Array = PackedVector3Array(), retained := 0, failure := "") -> void:
	clear()
	if accepted<0 or rejected<0 or retained<0 or retained>rejected or accepted+rejected!=units.size() or units.is_empty():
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
		var cause := failure if not failure.is_empty() else ("No move assigned" if retained==0 else "No new move")
		receipt_line=cause if not retained else "%s  /  %d kept route" % [cause,retained]
	elif rejected==0:
		receipt_line="Move assigned to %d" % accepted
	elif retained==0:
		receipt_line="%d assigned  /  %d no new route" % [accepted,rejected]
	elif retained==rejected:
		receipt_line="%d assigned  /  %d kept route" % [accepted,retained]
	else:
		receipt_line="%d assigned  /  %d kept  /  %d blocked" % [accepted,retained,rejected-retained]

func publish_notice(units: Array, now: int, line: String, detail: String) -> void:
	clear()
	selection_key=key(units)
	if selection_key.is_empty():
		return
	expires_at=now+SHOW_MS
	receipt_line=line
	receipt_detail=detail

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
	receipt_detail=""