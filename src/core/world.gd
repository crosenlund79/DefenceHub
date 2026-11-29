## Persistent geography: map sites and their damage state for one session.
class_name World
extends RefCounted

enum State { INTACT, DAMAGED, DESTROYED }

const TYPE_LABEL := {"city": "URBAN CENTRE", "plant": "CIVIL REACTOR", "silo": "LAUNCH FACILITY"}

var size := Vector2(SiteData.WORLD_WIDTH, SiteData.WORLD_HEIGHT)
var sites: Array[Dictionary] = []


func _init() -> void:
	for s in SiteData.SITES:
		var site: Dictionary = s.duplicate()
		site["state"] = State.INTACT
		sites.append(site)


## Raises a site's damage by `steps`. Returns the number of steps actually applied.
func damage_site(index: int, steps: int) -> int:
	if index < 0 or index >= sites.size():
		return 0
	var before: int = sites[index]["state"]
	var after := mini(before + steps, State.DESTROYED)
	sites[index]["state"] = after
	return after - before


func indices_of_type(type: String, include_destroyed := false) -> Array[int]:
	var out: Array[int] = []
	for i in sites.size():
		if sites[i]["type"] == type and (include_destroyed or sites[i]["state"] != State.DESTROYED):
			out.append(i)
	return out


func nearest_site(pos: Vector2, type := "", max_dist := INF, skip_destroyed := false) -> int:
	var best := -1
	var best_d := max_dist
	for i in sites.size():
		var s := sites[i]
		if type != "" and s["type"] != type:
			continue
		if skip_destroyed and s["state"] == State.DESTROYED:
			continue
		var d := pos.distance_to(s["pos"])
		if d < best_d:
			best_d = d
			best = i
	return best


func sites_within(pos: Vector2, radius: float) -> Array[int]:
	var out: Array[int] = []
	for i in sites.size():
		if pos.distance_to(sites[i]["pos"]) <= radius:
			out.append(i)
	return out


func count_state(state: int) -> int:
	var n := 0
	for s in sites:
		if s["state"] == state:
			n += 1
	return n


## Short readable grid reference, e.g. "M-07".
func grid_ref(pos: Vector2) -> String:
	var col := clampi(int(pos.x / size.x * 24.0), 0, 23)
	var row := clampi(int(pos.y / size.y * 15.0), 0, 14)
	return "%s-%02d" % [char(65 + col), row + 1]
