extends RefCounted
## Headquarters own links only. Leaf records in GameState.formations hold all stocks.
const LEVELS = ["Platoon","Battalion","Division","Army"]

static func rank_of(s, id: String) -> int:
	return 0 if s.formations.has(id) else int(s.commands.get(id,{}).get("level",-1))

static func record(s, id: String) -> Dictionary:
	return s.formations.get(id,s.commands.get(id,{}))

static func title(s, id: String) -> String:
	return record(s,id).get("callsign",id.trim_prefix("formation_").capitalize())

static func create(s, owner: String, level: int) -> String:
	if level<1 or level>3 or not s.depots.has(owner):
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

static func attach(s, country: String, ids: Array, parent: String) -> bool:
	if ids.is_empty() or (parent!="" and s.commands.get(parent,{}).get("owner")!=country):
		return false
	for id in ids:
		if record(s,id).get("owner")!=country or (parent!="" and rank_of(s,parent)!=rank_of(s,id)+1):
			return false
	for id in ids:
		record(s,id).hq = parent
	return true

static func leaves(s, id: String) -> Array:
	if s.formations.has(id):
		return [id]
	var result := []
	for child in s.commands.keys()+s.formations.keys():
		if record(s,child).get("hq","")==id:
			result.append_array(leaves(s,child))
	return result

static func valid(data: Dictionary) -> bool:
	var nodes = data.get("commands",{})
	if not nodes is Dictionary or not data.get("formations") is Dictionary:
		return false
	for id in nodes.keys()+data.formations.keys():
		var node = nodes.get(id,data.formations.get(id))
		if not node is Dictionary or not data.countries.has(node.get("owner")):
			return false
		var level = node.get("level",0)
		if not GameState.Forces.whole(level) or level>3 or nodes.has(id)!=(level>0):
			return false
		if nodes.has(id):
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
			if not p is Dictionary or p.get("owner")!=node.owner or p.get("level")!=level+1:
				return false
	return true
