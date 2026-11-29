## Headless game rules for one operation: incidents, intelligence, interventions,
## stability/escalation, geographic damage and end-of-session evaluation.
## Presentation listens to the signals; nothing here touches nodes.
class_name Simulation
extends RefCounted

signal incident_spawned(inc: Incident)
signal incident_resolved(inc: Incident)
signal launched(inc: Incident)
signal scan_completed(inc: Incident)
signal ground_dispatched(inc: Incident)
signal orbital_ordered(inc: Incident)
signal orbital_strike(pos: Vector2)
signal explosion(pos: Vector2, big: bool)
signal site_damaged(index: int, state: int)
signal logged(text: String, level: int)
signal event(name: String, data: Dictionary)
signal ended(reason: String)

enum Level { INFO, NOTICE, WARN, ALERT }

const K := Incident.Kind
const SUCCESS_OUTCOMES := ["contained", "intercepted", "pacified", "neutralised", "silo_destroyed", "plant_sacrificed"]
const FALSE_EXPLANATIONS := [
	"METEOROLOGICAL BALLOON", "FLOCK OF MIGRATORY BIRDS", "REFLECTION FROM A GREENHOUSE ROOF",
	"MALFUNCTIONING TELEVISION MAST", "AGRICULTURAL BURNING", "AN UNUSUALLY WARM TRUCK",
	"ATMOSPHERIC DUCTING", "OUR OWN SENSOR CALIBRATION", "A CHILD'S TELESCOPE", "A LARGE COW",
]

var cfg: Balance
var world: World
var rng := RandomNumberGenerator.new()
var time := 0.0
var stability := 0.0
var viability := 0.0
var active: Array[Incident] = []
var history: Array[Incident] = []
var is_over := false
var end_reason := ""
var stats := {
	"detected": 0, "resolved": 0, "successful": 0, "unnecessary": 0, "disproportionate": 0,
	"failed": 0, "impacts": 0, "restraint": 0, "filed_wrong": 0, "scans": 0, "orbital": 0, "ground": 0,
	"retaliations": 0,
}

var _next_spawn := 0.0
var _next_id := 1
var _scheduled: Array[Dictionary] = []
var _band := 0
var _fleet_marks: Array[float] = [0.25, 0.5, 0.75, 0.9]
var _viability_marks: Array[float] = [75.0, 50.0, 30.0]
var _restraint_streak := 0
var _any_damage := false


func _init(config: Balance = null, seed_value := -1) -> void:
	cfg = config if config != null else Balance.new()
	world = World.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	stability = cfg.stability_start
	viability = cfg.viability_start
	_next_spawn = cfg.first_incident_delay
	_band = _stability_band()


func start() -> void:
	event.emit("start", {})
	logged.emit("SHIFT COMMENCED. SURVEILLANCE OF SOL-3 ACTIVE.", Level.INFO)


# --- Queries -----------------------------------------------------------------

func progress() -> float:
	return clampf(time / cfg.session_seconds, 0.0, 1.0)


func time_left() -> float:
	return maxf(cfg.session_seconds - time, 0.0)


func escalation() -> float:
	return clampf(0.55 * (1.0 - stability / cfg.stability_max) + 0.45 * progress(), 0.0, 1.0)


func agitation_label() -> String:
	return ["COMPOSED", "UNEASY", "VOLATILE", "HYSTERICAL"][_stability_band()]


func stability_band() -> int:
	return _stability_band()


func accuracy(inc: Incident) -> float:
	var table := cfg.intel_accuracy
	var a: float = table[mini(inc.intel, table.size() - 1)]
	a -= cfg.low_stability_accuracy_penalty * (1.0 - stability / cfg.stability_max)
	return clampf(a, 0.05, 0.99)


func radiation_trend(inc: Incident) -> int:
	var h := inc.radiation_history
	if h.size() < 6:
		return 0
	var diff := h[h.size() - 1] - h[maxi(0, h.size() - 9)]
	if diff > 0.35:
		return 1
	if diff < -0.35:
		return -1
	return 0


func site_name(index: int) -> String:
	return "" if index < 0 else str(world.sites[index]["name"])


func describe_origin(inc: Incident) -> String:
	var idx := world.nearest_site(inc.origin_pos, "", 30.0)
	if idx < 0:
		return "UNPOPULATED SECTOR %s" % world.grid_ref(inc.origin_pos)
	var s := world.sites[idx]
	return "NEAR %s [%s] · %s" % [s["name"], s["country"], World.TYPE_LABEL[s["type"]]]


func get_incident(id: int) -> Incident:
	for inc in active:
		if inc.id == id:
			return inc
	return null


# --- Simulation step ---------------------------------------------------------

func step(dt: float) -> void:
	if is_over or dt <= 0.0:
		return
	time += dt
	var regen := cfg.stability_regen
	if stability < cfg.stability_low_threshold:
		regen += cfg.stability_regen_low_bonus
	_set_stability(stability + regen * dt)

	_next_spawn -= dt
	if _next_spawn <= 0.0:
		if active.size() < cfg.max_active_incidents:
			_spawn_scheduled_or_random()
		var base := lerpf(cfg.spawn_interval_start, cfg.spawn_interval_end, progress())
		base *= lerpf(1.0, cfg.low_stability_spawn_factor, 1.0 - stability / cfg.stability_max)
		_next_spawn = base * rng.randf_range(1.0 - cfg.spawn_interval_jitter, 1.0 + cfg.spawn_interval_jitter)

	for s in _scheduled.duplicate():
		s["t"] -= dt
		if s["t"] <= 0.0:
			_scheduled.erase(s)
			var inc := spawn(s["kind"], s["near"])
			if inc != null:
				inc.retaliation = s.get("retaliation", false)

	for inc in active.duplicate():
		_update_incident(inc, dt)

	_check_band()
	_check_marks()
	if viability <= 0.0:
		_end("viability")
	elif time >= cfg.session_seconds:
		_end("fleet")


func _spawn_scheduled_or_random() -> void:
	var kind: int
	if stats["detected"] == 0:
		kind = K.PLANT
	elif stats["detected"] == 1:
		kind = K.FALSE_SIGNAL
	else:
		kind = _roll_kind()
	spawn(kind)
	if kind == K.SRBM and rng.randf() < cfg.salvo_chance_low_stability * (1.0 - stability / cfg.stability_max):
		_scheduled.append({"t": rng.randf_range(1.0, 2.5), "kind": K.SRBM, "near": active.back().origin_pos if not active.is_empty() else Vector2(-1, -1)})


func _roll_kind() -> int:
	var e := escalation()
	var keys := ["false", "plant", "srbm", "icbm"]
	var weights: Array[float] = []
	var total := 0.0
	for key in keys:
		var w := lerpf(float(cfg.weights_calm.get(key, 0.0)), float(cfg.weights_crisis.get(key, 0.0)), e)
		if key == "icbm" and progress() < cfg.icbm_unlock_progress:
			w = 0.0
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return [K.FALSE_SIGNAL, K.PLANT, K.SRBM, K.ICBM][i]
	return K.FALSE_SIGNAL


## Creates an incident of `kind`; falls back to a false signal if no valid site exists.
func spawn(kind: int, near := Vector2(-1, -1)) -> Incident:
	var inc := Incident.new()
	inc.seed_f = rng.randf() * 100.0
	inc.flavor = rng.randi()
	inc.kind = kind as Incident.Kind
	var ok := true
	match kind:
		K.PLANT:
			ok = _setup_plant(inc)
		K.SRBM, K.ICBM:
			ok = _setup_missile(inc, near)
			if not ok:
				inc.kind = (K.ICBM if kind == K.SRBM else K.SRBM) as Incident.Kind
				ok = _setup_missile(inc, near)
	if not ok or inc.kind == K.FALSE_SIGNAL:
		inc.kind = K.FALSE_SIGNAL
		_setup_false(inc)
	inc.id = _next_id
	_next_id += 1
	inc.code = "SIG-%04d" % inc.id
	inc.detected_at = time
	inc.origin_pos = inc.pos
	_roll_truth(inc)
	inc.radiation_shown = _radiation_reading(inc)
	inc.radiation_history.append(inc.radiation_shown)
	active.append(inc)
	stats["detected"] += 1
	incident_spawned.emit(inc)
	logged.emit("%s  UNIDENTIFIED SIGNAL — %s" % [inc.code, describe_origin(inc)], Level.NOTICE)
	return inc


func _occupied(site: int) -> bool:
	for inc in active:
		if inc.origin_site == site:
			return true
	return false


func _setup_plant(inc: Incident) -> bool:
	var plants := world.indices_of_type("plant").filter(func(i): return not _occupied(i))
	if plants.is_empty():
		return false
	inc.origin_site = plants[rng.randi() % plants.size()]
	inc.pos = world.sites[inc.origin_site]["pos"]
	inc.timer_total = rng.randf_range(cfg.plant_countdown.x, cfg.plant_countdown.y)
	inc.timer = inc.timer_total
	inc.mimic = K.FALSE_SIGNAL if rng.randf() < 0.6 else K.SRBM
	return true


func _setup_missile(inc: Incident, near: Vector2) -> bool:
	var silos := world.indices_of_type("silo").filter(func(i): return not _occupied(i))
	if silos.is_empty():
		return false
	if near.x >= 0.0:
		silos.sort_custom(func(a, b): return near.distance_to(world.sites[a]["pos"]) < near.distance_to(world.sites[b]["pos"]))
		var head := silos.slice(0, 3)
		head.shuffle()
		silos = head + silos.slice(3)
	else:
		silos.shuffle()
	var cities := world.indices_of_type("city")
	for silo in silos:
		var from: Vector2 = world.sites[silo]["pos"]
		var options: Array = []
		for c in cities:
			var d := from.distance_to(world.sites[c]["pos"])
			if inc.kind == K.SRBM and d >= cfg.srbm_range.x and d <= cfg.srbm_range.y:
				options.append(c)
			elif inc.kind == K.ICBM and d >= cfg.icbm_min_range:
				options.append(c)
		if options.is_empty():
			continue
		inc.origin_site = silo
		inc.pos = from
		inc.target_site = options[rng.randi() % options.size()]
		inc.target_pos = world.sites[inc.target_site]["pos"]
		var dist := from.distance_to(inc.target_pos)
		if inc.kind == K.SRBM:
			inc.speed = cfg.srbm_speed
			inc.arc_height = dist * 0.08
			inc.mimic = [K.FALSE_SIGNAL, K.FALSE_SIGNAL, K.PLANT, K.ICBM][rng.randi() % 4]
		else:
			inc.speed = cfg.icbm_speed
			inc.arc_height = dist * 0.16
			inc.mimic = K.SRBM if rng.randf() < 0.6 else K.FALSE_SIGNAL
		inc.prelaunch = rng.randf_range(cfg.missile_prelaunch.x, cfg.missile_prelaunch.y)
		return true
	return false


func _setup_false(inc: Incident) -> void:
	var roll := rng.randf()
	var at_silo := false
	var plants := world.indices_of_type("plant").filter(func(i): return not _occupied(i))
	var silos := world.indices_of_type("silo").filter(func(i): return not _occupied(i))
	if roll < 0.4 and not plants.is_empty():
		inc.origin_site = plants[rng.randi() % plants.size()]
		inc.pos = world.sites[inc.origin_site]["pos"]
		inc.mimic = K.PLANT
	elif roll < 0.65 and not silos.is_empty():
		inc.origin_site = silos[rng.randi() % silos.size()]
		inc.pos = world.sites[inc.origin_site]["pos"]
		inc.mimic = K.SRBM if rng.randf() < 0.6 else K.ICBM
		at_silo = true
	else:
		var cities := world.indices_of_type("city", true)
		var c: int = cities[rng.randi() % cities.size()]
		inc.pos = world.sites[c]["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 25.0)
		inc.mimic = [K.FALSE_SIGNAL, K.PLANT, K.SRBM, K.ICBM][rng.randi() % 4]
	if rng.randf() < cfg.false_moving_chance + (0.25 if at_silo else 0.0):
		inc.speed = rng.randf_range(cfg.false_drift_speed.x, cfg.false_drift_speed.y)
		inc.drift_dir = Vector2.from_angle(rng.randf() * TAU)
	inc.timer_total = rng.randf_range(cfg.false_lifetime.x, cfg.false_lifetime.y)
	inc.timer = inc.timer_total


func _roll_truth(inc: Incident) -> void:
	var a := accuracy(inc)
	for key in ["thermal", "emission", "summary", "dest", "crit", "class"]:
		inc.truth[key] = rng.randf() < a


func _radiation_true(inc: Incident) -> float:
	var launched_now := inc.prelaunch <= 0.0
	match inc.kind:
		K.PLANT:
			return 2.2 + 7.0 * (1.0 - inc.timer / inc.timer_total)
		K.SRBM:
			return 1.4 + (0.6 if launched_now else 0.0)
		K.ICBM:
			return 2.8 + (0.8 if launched_now else 0.0)
	var base: float = {K.PLANT: 3.6, K.SRBM: 1.6, K.ICBM: 2.6, K.FALSE_SIGNAL: 0.8}[inc.mimic]
	return base + 1.3 * sin(inc.age * 0.37 + inc.seed_f) + 0.7 * sin(inc.age * 0.91 + inc.seed_f * 2.0)


func _radiation_reading(inc: Incident) -> float:
	var amp := (1.0 - accuracy(inc)) * 3.2
	var noise := amp * (0.6 * sin(inc.age * 1.7 + inc.seed_f * 3.0) + 0.4 * sin(inc.age * 3.1 + inc.seed_f))
	return maxf(0.05, _radiation_true(inc) + noise)


func _update_incident(inc: Incident, dt: float) -> void:
	inc.age += dt
	if inc.scanning > 0.0:
		inc.scanning -= dt
		if inc.scanning <= 0.0:
			inc.scanning = 0.0
			inc.intel += 1
			stats["scans"] += 1
			_roll_truth(inc)
			scan_completed.emit(inc)
			logged.emit("%s  SCAN COMPLETE — INTEL LEVEL %d" % [inc.code, inc.intel], Level.INFO)
	if inc.orbital_left >= 0.0:
		inc.orbital_left -= dt
		if inc.orbital_left < 0.0:
			_resolve_orbital(inc)
			return
	if inc.ground_left > 0.0:
		inc.ground_left -= dt
		if inc.ground_left <= 0.0:
			inc.ground_left = 0.0
			_resolve_ground(inc)
			if inc.resolved:
				return

	var prev := inc.pos
	match inc.kind:
		K.PLANT:
			inc.timer -= dt
			if inc.timer <= 0.0:
				_plant_meltdown(inc)
				return
		K.SRBM, K.ICBM:
			if inc.prelaunch > 0.0:
				inc.prelaunch -= dt
				if inc.prelaunch <= 0.0:
					launched.emit(inc)
					logged.emit("%s  SIGNAL DISPLACEMENT DETECTED" % inc.code, Level.NOTICE)
			else:
				var total := maxf(inc.origin_pos.distance_to(inc.target_pos), 0.001)
				inc.travelled += inc.speed * dt
				var t := clampf(inc.travelled / total, 0.0, 1.0)
				inc.pos = inc.origin_pos.lerp(inc.target_pos, t) + Vector2.UP * inc.arc_height * sin(PI * t)
				if t >= 1.0:
					_missile_impact(inc)
					return
		K.FALSE_SIGNAL:
			inc.timer -= dt
			if inc.speed > 0.0:
				var side := inc.drift_dir.orthogonal()
				inc.pos += (inc.drift_dir + side * sin(inc.age * 1.3 + inc.seed_f) * 0.9) * inc.speed * dt
				inc.drift_dir = inc.drift_dir.rotated(sin(inc.age * 0.4 + inc.seed_f) * 0.25 * dt)
				inc.pos = inc.pos.clamp(Vector2.ZERO, world.size)
			if rng.randf() < dt * 0.5:
				inc.jitter = Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
			else:
				inc.jitter = inc.jitter.move_toward(Vector2.ZERO, dt * 4.0)
			if inc.timer <= 0.0:
				_dissipate(inc)
				return

	inc.velocity = (inc.pos - prev) / dt
	inc.trail_clock -= dt
	if inc.trail_clock <= 0.0 and inc.is_moving():
		inc.trail_clock = 0.3
		inc.trail.append(inc.pos)
		if inc.trail.size() > 60:
			inc.trail.remove_at(0)
	inc.radiation_clock -= dt
	if inc.radiation_clock <= 0.0:
		inc.radiation_clock = 0.5
		inc.radiation_shown = _radiation_reading(inc)
		inc.radiation_history.append(inc.radiation_shown)
		if inc.radiation_history.size() > 12:
			inc.radiation_history.remove_at(0)


# --- Orders ------------------------------------------------------------------

func order_scan(inc: Incident) -> String:
	var err := _order_check(inc, cfg.cost_scan)
	if err != "":
		return err
	if inc.scanning > 0.0:
		return "SCAN ALREADY IN PROGRESS"
	if inc.intel >= cfg.max_scans:
		return "SENSOR RESOLUTION LIMIT REACHED"
	_set_stability(stability - cfg.cost_scan)
	inc.scanning = cfg.scan_duration
	logged.emit("%s  ACTIVE SCAN INITIATED" % inc.code, Level.INFO)
	return ""


func order_ground(inc: Incident) -> String:
	var err := _order_check(inc, cfg.cost_ground)
	if err != "":
		return err
	if inc.ground_left > 0.0:
		return "GROUND TEAM ALREADY DEPLOYED"
	_set_stability(stability - cfg.cost_ground)
	inc.interventions += 1
	inc.filed = false
	stats["ground"] += 1
	inc.ground_total = cfg.ground_duration_moving if inc.is_moving() else cfg.ground_duration_static
	inc.ground_left = inc.ground_total
	ground_dispatched.emit(inc)
	logged.emit("%s  GROUND ASSETS DISPATCHED — ETA %ds" % [inc.code, int(inc.ground_total)], Level.NOTICE)
	return ""


func order_orbital(inc: Incident) -> String:
	var err := _order_check(inc, cfg.cost_orbital)
	if err != "":
		return err
	_set_stability(stability - cfg.cost_orbital)
	inc.interventions += 1
	inc.filed = false
	inc.ground_left = 0.0
	stats["orbital"] += 1
	inc.orbital_left = cfg.orbital_delay
	orbital_ordered.emit(inc)
	logged.emit("%s  ORBITAL ASSET ALIGNING" % inc.code, Level.WARN)
	return ""


func toggle_filed(inc: Incident) -> String:
	if inc == null or inc.resolved:
		return "NO TRACK SELECTED"
	if inc.ground_left > 0.0 or inc.orbital_left >= 0.0:
		return "OPERATION ALREADY UNDERWAY"
	inc.filed = not inc.filed
	logged.emit("%s  %s" % [inc.code, "FILED: NO ACTION REQUIRED" if inc.filed else "RETURNED TO ACTIVE REVIEW"], Level.INFO)
	return ""


func _order_check(inc: Incident, cost: float) -> String:
	if inc == null or inc.resolved:
		return "NO TRACK SELECTED"
	if is_over:
		return "OPERATION CONCLUDED"
	if inc.orbital_left >= 0.0:
		return "ORBITAL STRIKE IMMINENT"
	if stability < cost:
		return "INSUFFICIENT STABILITY RESERVE"
	return ""


# --- Outcomes ----------------------------------------------------------------

func _resolve_ground(inc: Incident) -> void:
	match inc.kind:
		K.FALSE_SIGNAL:
			stats["unnecessary"] += 1
			_set_stability(stability - cfg.penalty_ground_false)
			logged.emit("%s  GROUND TEAM REPORTS: %s. NO THREAT." % [inc.code, FALSE_EXPLANATIONS[inc.flavor % FALSE_EXPLANATIONS.size()]], Level.WARN)
			event.emit("ground_unnecessary", {"code": inc.code})
			_resolve(inc, "dismissed")
		K.PLANT:
			stats["successful"] += 1
			_set_stability(stability + cfg.reward_contained)
			logged.emit("%s  GROUND TEAM REPORTS CONTAINMENT ACHIEVED AT %s" % [inc.code, site_name(inc.origin_site)], Level.NOTICE)
			event.emit("ground_success", {"code": inc.code})
			_resolve(inc, "contained")
		_:
			if inc.prelaunch > 0.0:
				stats["successful"] += 1
				logged.emit("%s  LAUNCH FACILITY PACIFIED BEFORE LAUNCH" % inc.code, Level.NOTICE)
				event.emit("ground_success", {"code": inc.code})
				_resolve(inc, "pacified")
			elif inc.speed <= cfg.ground_max_target_speed:
				stats["successful"] += 1
				logged.emit("%s  INTERCEPTED BY GROUND-BASED ASSETS" % inc.code, Level.NOTICE)
				event.emit("ground_success", {"code": inc.code})
				_resolve(inc, "intercepted")
			else:
				stats["failed"] += 1
				logged.emit("%s  INTERCEPT FAILED — TARGET VELOCITY EXCEEDS GROUND CAPABILITY" % inc.code, Level.ALERT)
				event.emit("ground_failed", {"code": inc.code})


func _resolve_orbital(inc: Incident) -> void:
	orbital_strike.emit(inc.pos)
	var outcome := "neutralised"
	match inc.kind:
		K.FALSE_SIGNAL:
			stats["unnecessary"] += 1
			_set_stability(stability - cfg.penalty_orbital_false)
			for idx in world.sites_within(inc.pos + inc.jitter, cfg.orbital_collateral_radius):
				_damage(idx, 1)
			logged.emit("%s  ORBITAL STRIKE COMPLETE. TARGET WAS %s." % [inc.code, FALSE_EXPLANATIONS[inc.flavor % FALSE_EXPLANATIONS.size()]], Level.ALERT)
			event.emit("orbital_unnecessary", {"code": inc.code})
			outcome = "wasted"
		K.PLANT:
			stats["disproportionate"] += 1
			stats["successful"] += 1
			_set_stability(stability - cfg.penalty_orbital_plant)
			_damage(inc.origin_site, 1)
			logged.emit("%s  REACTOR EXCURSION TERMINATED. SO WAS MOST OF THE REACTOR." % inc.code, Level.WARN)
			event.emit("orbital_disproportionate", {"code": inc.code})
			outcome = "plant_sacrificed"
		K.SRBM:
			stats["successful"] += 1
			if inc.prelaunch > 0.0:
				_damage(inc.origin_site, 2)
				outcome = "silo_destroyed"
			else:
				stats["disproportionate"] += 1
				_set_stability(stability - cfg.penalty_orbital_srbm)
				event.emit("orbital_disproportionate", {"code": inc.code})
			logged.emit("%s  TARGET ELIMINATED FROM ORBIT" % inc.code, Level.NOTICE)
		K.ICBM:
			stats["successful"] += 1
			if inc.prelaunch > 0.0:
				_damage(inc.origin_site, 2)
				outcome = "silo_destroyed"
			logged.emit("%s  TARGET ELIMINATED FROM ORBIT" % inc.code, Level.NOTICE)
			event.emit("orbital_success", {"code": inc.code})
	var chance := cfg.retaliation_chance_orbital + cfg.retaliation_chance_low_stability * (1.0 - stability / cfg.stability_max)
	if rng.randf() < chance:
		_schedule_retaliation(inc.pos)
	_resolve(inc, outcome)


func _schedule_retaliation(near: Vector2) -> void:
	var kind := K.ICBM if progress() >= cfg.icbm_unlock_progress and rng.randf() < 0.4 else K.SRBM
	_scheduled.append({"t": rng.randf_range(3.0, 6.0), "kind": kind, "near": near, "retaliation": true})
	stats["retaliations"] += 1
	logged.emit("HUMAN DEFENSIVE POSTURE ESCALATING — LAUNCH PREPARATIONS SUSPECTED", Level.WARN)
	event.emit("retaliation", {})


func _plant_meltdown(inc: Incident) -> void:
	stats["impacts"] += 1
	_set_stability(stability - cfg.impact_plant)
	_damage(inc.origin_site, 1)
	var city := world.nearest_site(inc.pos, "city", cfg.fallout_radius)
	if city >= 0:
		_damage(city, 1)
	explosion.emit(inc.pos, false)
	logged.emit("%s  CONTAINMENT FAILURE AT %s. FALLOUT DISPERSING." % [inc.code, site_name(inc.origin_site)], Level.ALERT)
	event.emit("plant_meltdown", {"site": site_name(inc.origin_site)})
	if inc.filed:
		stats["filed_wrong"] += 1
		event.emit("filed_wrong", {"code": inc.code})
	_resolve(inc, "meltdown")


func _missile_impact(inc: Incident) -> void:
	stats["impacts"] += 1
	if inc.kind == K.SRBM:
		_set_stability(stability - cfg.impact_srbm)
		_damage(inc.target_site, 1)
		explosion.emit(inc.pos, false)
		event.emit("srbm_impact", {"site": site_name(inc.target_site)})
	else:
		_set_stability(stability - cfg.impact_icbm)
		_damage(inc.target_site, 2)
		for idx in world.sites_within(inc.pos, cfg.icbm_blast_radius):
			if idx != inc.target_site:
				_damage(idx, 1)
		explosion.emit(inc.pos, true)
		event.emit("icbm_impact", {"site": site_name(inc.target_site)})
		if rng.randf() < cfg.retaliation_chance_icbm_impact:
			_schedule_retaliation(inc.target_pos)
	logged.emit("%s  DETONATION AT %s" % [inc.code, site_name(inc.target_site)], Level.ALERT)
	if inc.filed:
		stats["filed_wrong"] += 1
		event.emit("filed_wrong", {"code": inc.code})
	_resolve(inc, "impact")


func _dissipate(inc: Incident) -> void:
	if inc.interventions == 0:
		stats["restraint"] += 1
		_restraint_streak += 1
		if _restraint_streak >= 2:
			_restraint_streak = 0
			event.emit("restraint", {})
	else:
		stats["unnecessary"] += 1
	logged.emit("%s  SIGNAL LOST. NO FURTHER ACTIVITY." % inc.code, Level.INFO)
	_resolve(inc, "dissipated")


func _damage(index: int, steps: int) -> void:
	if index < 0:
		return
	var applied := world.damage_site(index, steps)
	if applied <= 0:
		return
	var site := world.sites[index]
	var weight: float = {"city": cfg.damage_city, "plant": cfg.damage_plant, "silo": cfg.damage_silo}[site["type"]]
	viability = maxf(0.0, viability - weight * applied)
	site_damaged.emit(index, site["state"])
	if not _any_damage:
		_any_damage = true
		event.emit("first_damage", {"site": site["name"]})
	if site["state"] == World.State.DESTROYED and site["type"] == "city":
		event.emit("city_destroyed", {"site": site["name"]})


func _resolve(inc: Incident, outcome: String) -> void:
	inc.resolved = true
	inc.outcome = outcome
	inc.velocity = Vector2.ZERO
	inc.scanning = 0.0
	inc.ground_left = 0.0
	inc.orbital_left = -1.0
	active.erase(inc)
	history.append(inc)
	if outcome in SUCCESS_OUTCOMES or outcome in ["dismissed", "wasted"]:
		stats["resolved"] += 1
	incident_resolved.emit(inc)


func _set_stability(value: float) -> void:
	stability = clampf(value, 0.0, cfg.stability_max)


func _stability_band() -> int:
	if stability >= 60.0:
		return 0
	if stability >= cfg.stability_low_threshold:
		return 1
	if stability >= cfg.stability_critical_threshold:
		return 2
	return 3


func _check_band() -> void:
	var b := _stability_band()
	if b == _band:
		return
	if b > _band and b >= 2:
		event.emit("stability_critical" if b == 3 else "stability_low", {})
		logged.emit("HUMAN AGITATION INDEX: %s" % agitation_label(), Level.WARN)
	elif b == 0 and _band >= 2:
		event.emit("stability_recovered", {})
	_band = b


func _check_marks() -> void:
	if not _fleet_marks.is_empty() and progress() >= _fleet_marks[0]:
		var pct := int(round(_fleet_marks.pop_front() * 100.0))
		event.emit("fleet", {"pct": pct})
		logged.emit("FLEET APPROACH %d%% COMPLETE" % pct, Level.INFO)
	if not _viability_marks.is_empty() and viability < _viability_marks[0]:
		event.emit("viability", {"value": int(_viability_marks.pop_front())})


func _end(reason: String) -> void:
	is_over = true
	end_reason = reason
	logged.emit("FLEET IN ORBIT. SHIFT CONCLUDED." if reason == "fleet" else "PLANETARY VIABILITY EXHAUSTED. SHIFT TERMINATED.", Level.ALERT)
	ended.emit(reason)


# --- Evaluation --------------------------------------------------------------

func evaluate() -> Dictionary:
	var v := viability
	var acq := ""
	var level := 0
	if end_reason == "viability" or v < 25.0:
		acq = "OPERATOR PERFORMANCE UNACCEPTABLE"
		level = 4
	elif v >= 85.0:
		acq = "ACQUISITION APPROVED"
	elif v >= 70.0:
		acq = "ACQUISITION APPROVED WITH RESERVATIONS"
		level = 1
	elif v >= 50.0:
		acq = "ACQUISITION VALUE SIGNIFICANTLY REDUCED"
		level = 2
	else:
		acq = "ACQUISITION COMPROMISED"
		level = 3
	var score: int = 50 + stats["successful"] * 6 + stats["restraint"] * 3 - stats["unnecessary"] * 8 \
		- stats["disproportionate"] * 4 - stats["impacts"] * 6 - stats["filed_wrong"] * 4
	var op := ""
	if score >= 85:
		op = "COMMENDED. COMMENDATION WITHHELD PENDING AUDIT."
	elif score >= 65:
		op = "SATISFACTORY. NO FURTHER REMARKS."
	elif score >= 45:
		op = "ADEQUATE. BARELY."
	elif score >= 25:
		op = "PLACED UNDER REVIEW."
	else:
		op = "SCHEDULED FOR REASSIGNMENT TO ASTEROID SURVEY."
	var remarks: Array[String] = []
	if stats["unnecessary"] >= 3:
		remarks.append("OPERATOR DISPLAYS AN ENTHUSIASM FOR INTERVENTION THAT EXCEEDS REQUIREMENTS.")
	if stats["restraint"] >= 4:
		remarks.append("RESTRAINT IN THE FACE OF NOTHING WAS NOTED AND APPRECIATED.")
	if stats["disproportionate"] >= 2:
		remarks.append("ORBITAL ASSETS ARE NOT A SUBSTITUTE FOR JUDGEMENT.")
	if stats["filed_wrong"] >= 1:
		remarks.append("SIGNALS FILED AS BENIGN WERE, ON REVIEW, NOT BENIGN.")
	if world.count_state(World.State.DESTROYED) >= 3:
		remarks.append("SEVERAL ASSETS WILL REQUIRE RECONSTRUCTION AT OPERATOR EXPENSE.")
	if stats["retaliations"] >= 2:
		remarks.append("HUMAN RETALIATION WAS PROVOKED REPEATEDLY. THEY REMEMBER.")
	if remarks.is_empty():
		remarks.append("NO IRREGULARITIES WORTH THE PAPERWORK.")
	return {"acquisition": acq, "level": level, "operator": op, "score": score, "remarks": remarks}
