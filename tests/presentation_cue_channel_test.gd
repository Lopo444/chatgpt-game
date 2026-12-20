extends SceneTree

const Channel := preload("res://src/tactical/presentation_cue_channel.gd")

func _initialize() -> void:
	var c := Channel.new()
	var cues: Array[Dictionary] = [{"id":&"movement_sound","at":.18},{"id":&"settle_audio","at":.62}]
	var epoch := c.bind(&"world")
	var checks := [epoch>0, c.start(1,&"transition",.8,cues),
		c.advance(.12).is_empty(),c.advance(.50,true).is_empty(),
		is_equal_approx(c.state().phase,.15),c.advance(.08)==[&"movement_sound"],
		not c.start(1,&"transition",.8,cues)]
	var old_state := c.state()
	var fp := c.bind(&"first_person")
	checks.append(is_equal_approx(old_state.phase,c.state().phase) and
		not c.owns(&"world",epoch) and c.owns(&"first_person",fp))
	checks.append(not c.unbind(&"world",epoch))
	checks.append(c.advance(.45)==[&"settle_audio"] and c.advance(.8).is_empty())
	checks.append(c.unbind(&"first_person",fp))
	checks.append(c.start(2,&"transition",.8,cues) and c.advance(.5).is_empty())
	var back := c.bind(&"world")
	checks.append(back>fp and c.advance(.20)==[&"settle_audio"])
	checks.append(not c.start(3,&"broken",.6,[{"id":&"bad","at":.8}]))
	checks.append(not c.start(3,&"broken",.8,[{"id":&"same","at":0.},{"id":&"same","at":.2}]))
	checks.append(c.state().sequence==2)
	c.retire()
	checks.append(not c.owns(&"world",back) and c.bind(&"first_person")==0 and c.advance(1.).is_empty())
	var failures := checks.count(false)
	print("Presentation cue channel checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	quit(int(failures>0))
