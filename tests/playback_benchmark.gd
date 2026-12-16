extends SceneTree
## Optional wall-time probe. No synthetic delta or fixed-FPS command-line option.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := GameManager.new()
	root.add_child(game)
	game.start_new_game("usa")
	var failed := false
	for speed in [0,1,2,4,8]:
		game.simulation_clock.reset()
		if speed:
			game.set_speed_multiplier(speed)
		var start := Time.get_ticks_usec()
		var initial := game.game_state.simulation_unix_time
		while Time.get_ticks_usec()-start<2100000:
			await process_frame
		var duration := (Time.get_ticks_usec()-start)/1e6
		var minutes := (game.game_state.simulation_unix_time-initial)/60.0
		print("%dx %.3fs %.0f complete minutes %.3f pending" % [speed,duration,minutes,game.simulation_clock.pending_minutes])
		if absf(minutes+game.simulation_clock.pending_minutes-duration*speed)>0.5:
			failed = true
	game.free()
	quit(1 if failed else 0)
