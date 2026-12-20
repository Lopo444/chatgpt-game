extends SceneTree
const Mask = preload("res://src/tactical/soft_smoke_mask.gd")
func _initialize() -> void:
	var a := Mask.image()
	var b := Mask.image()
	var opaque := 0
	var detail := {}
	var border := 0
	for y in a.get_height():
		for x in a.get_width():
			var pixel := a.get_pixel(x,y)
			if x==0 or x==a.get_width()-1 or y==0 or y==a.get_height()-1:
				border += int(pixel.a>0.)
			if pixel.a>.1:
				opaque += 1
				detail[roundi(pixel.r*255.)] = true
	var valid := a.get_data()==b.get_data() and a.get_size()==Vector2i(96,96) and 		border==0 and opaque>2000 and opaque<5300 and detail.size()>12
	print("Soft smoke valid=",valid," edge_nonzero=",border," visible_pixels=",opaque," tonal_levels=",detail.size())
	if "--export-soft-smoke" in OS.get_cmdline_user_args():
		var base := Image.create(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var r := ((Vector2(x,y)+Vector2(.5,.5))/96.*2.-Vector2.ONE).length()
				var alpha := lerpf(1.,.45,r/.46) if r<.46 else lerpf(.45,0.,clampf((r-.46)/.54,0.,1.))
				base.set_pixel(x,y,Color(1,1,1,alpha))
		var sheet := Image.create(384,192,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("353a36"))
		for y in range(0,192):
			for x in range(0,384):
				var diffuse := .7 + .1*sin(x*.056)*sin(y*.074)
				sheet.set_pixel(x,y,Color(.18,.205,.19).lightened(diffuse*.21))
		base.resize(150,150,Image.INTERPOLATE_CUBIC)
		a.resize(150,150,Image.INTERPOLATE_CUBIC)
		sheet.blend_rect(base,Rect2i(0,0,150,150),Vector2i(21,21))
		sheet.blend_rect(a,Rect2i(0,0,150,150),Vector2i(213,21))
		if sheet.save_png("user://soft_smoke_neutral_ab.png")!=OK:
			valid = false
	quit(int(not valid))
