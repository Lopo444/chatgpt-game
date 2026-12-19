extends RefCounted
## A seeded introductory campaign engagement. The same state and settlement
## code own the roster and outcome as for any other campaign battle.
const ID := "orchard_crossing"
const TITLE := "Orchard Crossing"
const SEED := 78
const LOCATION := Vector2(-121.49,38.58)
const LEAD := "formation_usa_line"
const OPPONENT := "formation_gbr_line"
const RESERVE := "formation_usa_mobile"
const DURATION := 600.0
const OBJECTIVE := "BRAVO"

static func applies(record: Dictionary) -> bool:
	return record.get("scenario","") == ID

static func target(objectives: Array) -> Dictionary:
	for point in objectives:
		if point.name == OBJECTIVE:
			return point
	return {}

static func status(elapsed: float, objectives: Array) -> String:
	var remaining := maxi(0,ceili(DURATION-elapsed))
	var owner := int(target(objectives).get("owner",-1))
	var label := "Neutral" if owner < 0 else ("Friendly" if owner == 0 else "Opposing")
	return "%s: %s   /   %02d:%02d left" % [OBJECTIVE,label,remaining/60,remaining%60]
