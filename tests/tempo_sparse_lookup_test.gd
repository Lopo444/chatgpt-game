extends SceneTree
const Grid := preload("res://src/tactical/field_neighborhood.gd")

class Dummy:
    var position := Vector3.ZERO
    var active := true
    func deployed() -> bool: return active

func _initialize() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 7143
    var dense := Grid.new()
    dense.use_sparse_lookup = false
    var sparse := Grid.new()
    var roster := []
    for i in 300:
        var u := Dummy.new()
        u.position = Vector3(rng.randi_range(-48,48)*10,0,rng.randi_range(-48,48)*10)
        roster.append(u)
    var checks := 0
    for epoch in 12:
        dense.rebuild(roster)
        sparse.rebuild(roster)
        # Move and undeploy after rebuild: the current membership is frozen
        # even when caller range checks subsequently see the live reference.
        for i in range(0,roster.size(),9):
            roster[i].position += Vector3(-10,0,20)
            roster[i].active = not roster[i].active
        for q in 240:
            var r: float = [0.,2.,9.,16.,26.,65.,185.,600.][q%8]
            var p := Vector3(rng.randi_range(-72,72)*10,0,rng.randi_range(-72,72)*10)
            if q%3==0:
                p += Vector3(1,0,-1)
            var expected := dense.candidates(p,r,[])
            var scratch := [42]
            var actual := sparse.candidates(p,r,scratch)
            if expected!=actual or scratch!=actual:
                printerr("TEMPO result mismatch ",epoch," / ",q)
                quit(1)
                return
            scratch.append(13)
            if actual.back()!=13 or sparse.candidates(p,r,[])!=expected:
                printerr("TEMPO scratch alias or mutation escaped query")
                quit(1)
                return
            checks += 1
    dense.rebuild([])
    sparse.rebuild([])
    if not sparse.candidates(Vector3.ZERO,700.,[]).is_empty():
        printerr("TEMPO stale actor after empty rebuild")
        quit(1)
        return
    print("TEMPO exact order parity passed: ",checks," queries")
    quit(0)
