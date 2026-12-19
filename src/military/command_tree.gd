extends RefCounted
## Headquarters own links only. Leaf records in GameState.formations hold all stocks.
# Levels are serialized IDs. Keep the original battalion, division and army IDs.
const LEVELS = ["Platoon","Battalion","Division","Army","Brigade","Corps","Army group","Theater"]
const ORDER = [0,1,4,2,5,3,6,7]
const MISSIONS = ["Inherit","Hold","Defend","Move","Support","Reserve"]

static func higher(parent: int, child: int) -> bool:
	return child in ORDER and ORDER.find(parent)>ORDER.find(child)

static func rank_of(s, id: String) -> int:
	return 0 if s.formations.has(id) else int(s.commands.get(id,{}).get("level",-1))

static func record(s, id: String) -> Dictionary:
	return s.formations.get(id,s.commands.get(id,{}))

static func title(s, id: String) -> String:
	return record(s,id).get("callsign",id.trim_prefix("formation_").capitalize())

static func create(s, owner: String, level: int) -> String:
	if level<1 or level>=LEVELS.size() or not s.depots.has(owner):
		return ""
	var depot: Dictionary = s.depots[owner]
	var id := "hq_%s_%d" % [owner,depot.serial]
	depot.serial += 1
	s.commands[id] = {"owner":owner,"level":level,"callsign":"%s %d"%[LEVELS[level],depot.serial-1]}
	return id

static func rename(s, id: String, label: String) -> bool:
	var name := label.strip_edges()
	if name.is_empty() or name.length()>32 or record(s,id).get("owner")!=s.selected_country_id:
		return false
	record(s,id).callsign = name
	return true

static func can_attach(s, country: String, ids: Array, parent: String) -> bool:
	if ids.is_empty() or (parent!="" and s.commands.get(parent,{}).get("owner")!=country):
		return false
	for id in ids:
		if record(s,id).get("owner")!=country or (parent!="" and not higher(rank_of(s,parent),rank_of(s,id))):
			return false
	return true

static func attach(s, country: String, ids: Array, parent: String) -> bool:
	if not can_attach(s,country,ids,parent):
		return false
	for id in ids:
		record(s,id).hq = parent
	return true

static func set_reserve(s, ids: Array, enabled: bool) -> bool:
	if ids.is_empty():
		return false
	for id in ids:
		if s.formations.get(id,{}).get("owner")!=s.selected_country_id:
			return false
	for id in ids:
		s.formations[id].reserve = enabled
	return true

static func reserved(s, id: String) -> bool:
	while id!="":
		var unit := record(s,id)
		if unit.get("reserve",false) or unit.get("objective",{}).get("kind")=="Reserve":
			return true
		id = unit.get("hq","")
	return false

static func authority(s, id: String) -> String:
	while id!="":
		var unit := record(s,id)
		if unit.has("objective"):
			return id
		id = unit.get("hq","")
	return ""

static func available(s, id: String) -> bool:
	var g: Dictionary = s.formations[id]
	return g.personnel>0 and not g.origin.is_empty() and g.target.is_empty() and not s.engaged(id)

static func strength(s, ids: Array) -> Dictionary:
	var unique := {}
	for id in ids:
		for leaf in leaves(s,id):
			unique[leaf] = true
	var result := {"people":0,"equipment":{},"supply":0,"count":unique.size(),"held":0,"ready":0}
	for id in unique:
		var g: Dictionary = s.formations[id]
		result.people += int(g.personnel)
		for item in g.equipment:
			result.equipment[item] = result.equipment.get(item,0)+int(g.equipment[item])
		result.supply += GameState.Forces.resources(g,s.simulation_unix_time).x
		if reserved(s,id):
			result.held += 1
			if available(s,id):
				result.ready += 1
	return result

# Store intent without changing current routes. Only an explicit dispatch issues orders.
static func assign(game, id: String, kind: String, point := Vector2.INF, battle := "") -> bool:
	var s: GameState = game.game_state
	if s.commands.get(id,{}).get("owner")!=s.selected_country_id or kind not in MISSIONS:
		return false
	var objective := {"kind":kind}
	if kind=="Inherit":
		s.commands[id].erase("objective")
		return true
	if kind in ["Move","Defend"]:
		if not point.is_finite():
			return false
		var area: Dictionary = game.world_simulation.subdivision_at(point)
		if area.is_empty() or not game.routes.access(s.selected_country_id,area.adm0):
			return false
		objective.point = area
	elif kind=="Support":
		if not game.battle_hosts.has(battle) or not s.battles.has(battle):
			return false
		var field = game.battle_hosts[battle].field
		if field.ended or field.operation.retreat[0] or s.formations[s.battles[battle].participants[0]].owner!=s.selected_country_id:
			return false
		objective.battle = battle
	s.commands[id].objective = objective
	return true

static func dispatch(game, id: String) -> int:
	var s: GameState = game.game_state
	if s.commands.get(id,{}).get("owner")!=s.selected_country_id:
		return 0
	var source := authority(s,id)
	if source=="":
		return 0
	var task: Dictionary = s.commands[source].objective
	var accepted := 0
	for leaf in leaves(s,id):
		if authority(s,leaf)!=source or reserved(s,leaf) or not available(s,leaf):
			continue
		if task.kind=="Support":
			if game.reinforce(task.battle,leaf):
				accepted += 1
		elif task.kind in ["Move","Defend"]:
			if task.kind=="Defend" and s.formations[leaf].origin.territory_id==task.point.territory_id:
				continue
			if game.order_formation(leaf,GameState.Forces.xy(task.point)):
				accepted += 1
	return accepted

static func leaves(s, id: String) -> Array:
	if s.formations.has(id):
		return [id]
	var result := []
	for child in s.commands.keys()+s.formations.keys():
		if record(s,child).get("hq","")==id:
			result.append_array(leaves(s,child))
	return result

static func valid_objective(task, owner: String, data: Dictionary, index) -> bool:
	if not task is Dictionary or task.get("kind") not in MISSIONS or task.kind=="Inherit":
		return false
	if task.kind=="Support":
		if not data.get("battles") is Dictionary or not task.get("battle") is String:
			return false
		var battle = data.battles.get(task.battle)
		if not battle is Dictionary or not battle.get("participants") is Array or battle.participants.is_empty():
			return false
		var lead = data.formations.get(battle.participants[0])
		return task.size()==2 and lead is Dictionary and lead.get("owner")==owner
	if task.kind not in ["Move","Defend"]:
		return task.size()==1
	var p = task.get("point")
	if not p is Dictionary or task.size()!=2:
		return false
	for axis in ["longitude","latitude"]:
		if typeof(p.get(axis)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(p[axis]):
			return false
	var actual: Dictionary = index.lookup(GameState.Forces.xy(p))
	if actual.is_empty():
		return false
	for key in ["territory_id","adm0","region_id","name"]:
		if actual[key]!=p.get(key):
			return false
	return true

static func valid(data: Dictionary) -> bool:
	var nodes = data.get("commands",{})
	if not nodes is Dictionary or not data.get("formations") is Dictionary:
		return false
	var index = null
	for id in nodes.keys()+data.formations.keys():
		var node = nodes.get(id,data.formations.get(id))
		if not node is Dictionary or not data.countries.has(node.get("owner")):
			return false
		var level = node.get("level",0)
		if not GameState.Forces.whole(level) or level>=LEVELS.size() or nodes.has(id)!=(level>0):
			return false
		if not node.get("reserve",false) is bool:
			return false
		if node.has("objective"):
			if index==null and node.objective is Dictionary and node.objective.get("kind") in ["Move","Defend"]:
				index = preload("res://src/world/admin_index.gd").new()
			if not nodes.has(id) or not valid_objective(node.objective,node.owner,data,index):
				return false
		if nodes.has(id):
			if data.formations.has(id) or node.has("reserve") or node.has("personnel") or node.has("equipment"):
				return false
			var prefix := "hq_%s_" % node.owner
			if not id is String or not id.begins_with(prefix) or not id.trim_prefix(prefix).is_valid_int() or int(id.trim_prefix(prefix))<=0 or int(id.trim_prefix(prefix))>=data.depots[node.owner].serial:
				return false
		var name = node.get("callsign","")
		if not name is String or name.length()>32:
			return false
		var parent = node.get("hq","")
		if not parent is String:
			return false
		if parent!="":
			var p = nodes.get(parent)
			if not p is Dictionary or p.get("owner")!=node.owner or not GameState.Forces.whole(p.get("level")) or not higher(int(p.level),int(level)):
				return false
	return true
