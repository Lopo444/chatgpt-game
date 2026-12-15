extends RefCounted
class_name TacticalBatchRunner
## Deterministic nonvisual simulation scaffold. It intentionally does not instantiate the live scene yet.
func run_seeded_batch(seeds: Array[int], blue_strength: float, red_strength: float) -> Array[Dictionary]:
    var results: Array[Dictionary] = []
    for seed in seeds:
        var rng := RandomNumberGenerator.new(); rng.seed = seed
        var blue_score := blue_strength * rng.randf_range(0.85,1.15)
        var red_score := red_strength * rng.randf_range(0.85,1.15)
        results.append({"seed":seed,"winner":"blue" if blue_score>red_score else "red","blue_score":blue_score,"red_score":red_score,"synthetic":true})
    return results
