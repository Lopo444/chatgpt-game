extends SceneTree
const Breakage = preload("res://src/tactical/structure_damage.gd")
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://phase6f_site")
	game.set_process(false)
	game.start_new_game("usa")
	await process_frame
	await process_frame
	var id := "formation_usa_mobile"
	assert(game.order_formation(id,Vector2(-121.49,38.58)) and game.negotiate("gbr","war"))
	GameState.Forces.settle(game.game_state.formations.formation_gbr_mobile,game.formation_location(id),game.game_state.simulation_unix_time)
	assert(game.intercept(id))
	var host = game.battle_host
	var f = host.field
	game.set_paused(true)
	var p := Vector3(22,0,25)
	f.damage.crater(f,p)
	var height: float = f.terrain_height_at(p)
	assert(height<f.terrain_services.base_surface(p)-.25)
	var house = f.obstacles.filter(func(o):return o.has("garrison"))[0]
	var index: int = f.obstacles.find(house)
	f.damage_structure(index,42,false)
	var a: Vector3 = house.node.to_global(Vector3(1.5,1,8))
	var b: Vector3 = house.node.to_global(Vector3(1.5,1,1))
	assert(is_inf(Breakage.segment(house,a,b)))
	assert(is_finite(Breakage.segment(house,a,house.node.to_global(Vector3(1.5,1,-6)))))
	assert(house.pieces.has("Lintel"))
	f.damage_structure(index,39,false)
	assert(not house.pieces.has("Lintel") and house.garrison.blocked==0 and house.has("pile"))
	var tree = f.obstacles.filter(func(o):return o.get("kind")=="forest_cluster" and not o.destroyed)[0]
	var tree_id: int = f.obstacles.find(tree)
	assert(f.intel.concealed(tree))
	f.damage.fell(f,tree_id)
	assert(not f.intel.concealed(tree))
	assert(tree.destroyed and f.obstacles.back().kind=="wood")
	var key: String = host.key
	host.focus_battle(false)
	game.enter_battle(key)
	assert(game.battle_host.field==f and f.terrain_height_at(p)==height)
	assert(game.save_game(1) and game.load_game(1))
	game.enter_battle(key)
	var restored = game.battle_host.field
	assert(restored!=f and absf(restored.terrain_height_at(p)-height)<.002)
	assert(restored.obstacles[index].garrison.integrity==19 and restored.obstacles[index].has("pile"))
	assert(restored.obstacles.any(func(o):return o.get("kind")=="rubble" and o.node.get_child(0).shape is CylinderShape3D))
	assert(restored.obstacles[tree_id].destroyed and restored.damage.fallen.has(str(tree_id)))
	restored.damage.crater(restored,p)
	assert(restored.terrain_height_at(p)<height)
	print("Saved floor ",height," second impact ",restored.terrain_height_at(p))
	await process_frame
	main.queue_free()
	await process_frame
	print("Damaged site tests passed.")
	quit()
