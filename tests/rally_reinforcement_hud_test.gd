extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const HUD := preload("res://src/ui/field_hud.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func run() -> void:
	root.size=Vector2i(960,540)
	var field = FIELD.instantiate()
	field.map_seed=81210
	field.map_size="small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await process_frame
	var hud=field.hud
	hud.toggle_drawer()
	var category: String=field.purchases.keys()[0]
	var title: String=field.purchases[category].keys()[0]
	var offer: Dictionary=field.purchases[category][title]
	field.objectives.command_points[0]=500
	hud.buy(category,title)
	hud.refresh(1.)
	await process_frame
	check(hud.status.text.contains("%d pending" % offer.count),"Real reserve buy appears as pending in ordinary Quick Battle.")
	check(hud.status.get_global_rect().end.x<=hud.size.x and not hud.status.text.contains("\n"),
		"Narrow viewport retains a bounded single-line status.")
	for button in hud.buttons:
		check(button.disabled,"Pending reserve still obeys normal purchase ownership.")
	check(HUD.reserve_status_line({"state":"blocked","count":3,"eta":1.})=="3 waiting / entry blocked","Blocked retry is not shown as an ETA.")
	check(HUD.reserve_status_line({"state":"arrived","count":3})=="3 arrived","Resolved status is distinct from the dispatch timer.")
	check(HUD.friendly_wave_ids({"ally":{"owner":"blue"},"opposing":{"owner":"red"}},{"ally":{},"opposing":{"sector":"Unknown"},"missing":{}},"blue")==["ally"],
		"Campaign support dropdown filters opposing and absent formations before display.")
	var p: Dictionary={"longitude":2.,"latitude":3.}
	var other: Dictionary={"longitude":3.,"latitude":3.}
	check(HUD.wave_at_site({"origin":p,"target":{}},{"site":p}),"Travel completed at this battle should show ready.")
	check(not HUD.wave_at_site({"origin":other,"target":{}},{"site":p}),"A stopped wave elsewhere cannot say arrived.")
	check(not HUD.wave_at_site({"origin":p,"target":other},{"site":p}),"Still traveling cannot say ready.")
	await verify_campaign_drawer(field,hud,p,other)
	field.free()
	print("Rally HUD failures=",errors)
	quit(int(errors>0))

func verify_campaign_drawer(field, hud, site: Dictionary, other: Dictionary) -> void:
	root.size=Vector2i(1280,720)
	site["adm0"]="blue"
	var host = preload("res://src/tactical/campaign_field.gd").new()
	host.manager = GameManager.new()
	field.host = host
	hud.waves=OptionButton.new()
	hud.waves.fit_to_longest_item=false
	hud.waves.clip_text=true
	hud.entry=HBoxContainer.new()
	hud.menu.add_child(hud.waves)
	hud.menu.add_child(hud.entry)
	var gs := GameState.new()
	gs.selected_country_id="blue"
	var kind: String=GameState.Forces.templates.keys()[0]
	gs.formations={
		"friendly":{"owner":"blue","kind":kind,"personnel":12,"origin":other,"target":site,"equipment":{"rifle_squad":2}},
		"secret":{"owner":"red","kind":kind,"personnel":9876,"origin":site,"target":{},"equipment":{"hidden_equipment":99}}}
	var rec := {"site":site,"participants":[],"waves":{"friendly":{"arrival":90,"sector":""},"secret":{"arrival":0,"sector":"Unknown"}}}
	hud.blocked["secret"]="UNDISCLOSED ENEMY REASON"
	hud.refresh_waves(gs,rec)
	await process_frame
	check(hud.waves.item_count==1 and hud.status.text.contains("Traveling") and not hud.entry.visible,"Traveling friendly only; no entry or opposing count.")
	hud.layout_rts()
	hud.fit_drawer()
	var expanded: Rect2=hud.menu_frame.get_global_rect()
	hud.toggle_drawer()
	check(not hud.menu_frame.visible,"Drawer collapses without requiring a selection.")
	# Roundtrip the same serializable campaign wave and formation fields passed to the HUD.
	gs.formations.friendly.target={}
	gs.formations=JSON.parse_string(JSON.stringify(gs.formations))
	rec=JSON.parse_string(JSON.stringify(rec))
	hud.refresh_waves(gs,rec)
	hud.toggle_drawer()
	await process_frame
	hud.layout_rts()
	hud.fit_drawer()
	check(hud.menu_frame.get_global_rect().size.x==expanded.size.x and hud.menu_frame.get_global_rect().end.x<=hud.size.x,"Drawer width remains stable through roundtrip.")
	check(hud.status.text.contains("Not at battle") and not hud.entry.visible,"Cancelled wave stays away after reload.")
	check(not hud.status.tooltip_text.contains("hidden equipment") and not hud.status.text.contains("9876"),"No opposing strength or equipment in text and tooltip.")
	gs.formations.friendly.origin=site
	hud.refresh_waves(gs,rec)
	check(hud.entry.visible and hud.status.text.contains("Ready"),"Only genuinely present friendly wave exposes entry controls.")

	hud.blocked["friendly"]="Last attempt failed / West"
	hud.refresh_waves(gs,rec)
	check(hud.status.text.contains("West"),"The last unsuccessful friendly attempt remains visible.")
	gs.formations.friendly.target=other
	hud.refresh_waves(gs,rec)
	check(not hud.status.tooltip_text.contains("West") and not hud.entry.visible and not hud.blocked.has("friendly"),
		"Travel resets the old failed-attempt text and control.")
	gs.formations.friendly.target={}
	rec.waves.friendly.sector="East"
	hud.refresh_waves(gs,rec)
	check(hud.status.text.contains("Deployed") and not hud.entry.visible,"Deployment disables entry.")
	rec.waves.erase("friendly")
	hud.refresh_waves(gs,rec)
	check(hud.waves.item_count==0 and hud.waves.tooltip_text=="" and hud.status.tooltip_text=="" and not hud.entry.visible,
		"Removing a friendly wave clears its caption and leaves nothing from the enemy.")
	field.host = null
	host.manager.free()
	host.free()
