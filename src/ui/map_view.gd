## The surveillance map: geography, sites and damage, signals, operations and
## effects. Reads Simulation state each frame; owns only visual effects.
class_name MapView
extends Control

signal incident_clicked(inc: Incident)

const SWEEP_PERIOD := 7.0
const PICK_RADIUS := 22.0
const SITE_COLOR := Color(0.5, 0.82, 0.62, 0.95)

var sim: Simulation
var world: World
var selected: Incident
var show_labels := true
## Menu background: a few harmless drifting blips when no simulation is bound.
var decorative := false
var alarm := 0.0
var _tex: Texture2D
var _t := 0.0
var _effects: Array[Dictionary] = []
var _hover_site := -1
var _hover_inc: Incident
var _decor: Array[Dictionary] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex = AssetResolver.texture("world_map")
	if world == null:
		world = sim.world if sim != null else World.new()
	if sim == null and decorative:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in 5:
			var s: Dictionary = world.sites[rng.randi() % world.sites.size()]
			_decor.append({"pos": s["pos"], "phase": rng.randf(), "drift": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 3.0)})


func bind(simulation: Simulation) -> void:
	sim = simulation
	world = sim.world
	sim.incident_spawned.connect(func(inc): add_effect("ping", inc.pos))
	sim.explosion.connect(func(p, big): add_effect("blast_big" if big else "blast", p))
	sim.orbital_strike.connect(func(p): add_effect("beam", p))
	sim.scan_completed.connect(func(inc): add_effect("scanned", inc.pos))
	sim.incident_resolved.connect(_on_resolved)


func _on_resolved(inc: Incident) -> void:
	var text: String = {
		"contained": "CONTAINED", "intercepted": "INTERCEPTED", "pacified": "PACIFIED", "neutralised": "NEUTRALISED",
		"silo_destroyed": "SITE ERASED", "plant_sacrificed": "NEUTRALISED", "dissipated": "SIGNAL LOST",
		"dismissed": "NOTHING FOUND", "wasted": "NOTHING THERE", "meltdown": "MELTDOWN", "impact": "DETONATION",
	}.get(inc.outcome, inc.outcome.to_upper())
	var col := Look.TEXT_DIM if inc.outcome == "dissipated" else (Look.RED if inc.outcome in ["meltdown", "impact"] else Look.GREEN)
	_effects.append({"kind": "text", "pos": inc.pos, "t": 0.0, "dur": 2.8, "text": text, "color": col})


func add_effect(kind: String, pos: Vector2) -> void:
	var dur: float = {"ping": 1.6, "blast": 2.4, "blast_big": 3.2, "beam": 1.4, "scanned": 0.8}.get(kind, 1.5)
	_effects.append({"kind": kind, "pos": pos, "t": 0.0, "dur": dur})


func map_rect() -> Rect2:
	var aspect := world.size.x / world.size.y
	var w := size.x
	var h := w / aspect
	if h > size.y:
		h = size.y
		w = h * aspect
	return Rect2(((size - Vector2(w, h)) / 2.0).floor(), Vector2(w, h).floor())


func to_screen(p: Vector2) -> Vector2:
	var r := map_rect()
	return r.position + p / world.size * r.size


func _process(delta: float) -> void:
	_t += delta
	for e in _effects.duplicate():
		e["t"] += delta
		if e["t"] >= e["dur"]:
			_effects.erase(e)
	var m := get_local_mouse_position()
	_hover_inc = _pick(m) if sim != null else null
	_hover_site = -1
	var best := 9.0
	for i in world.sites.size():
		var d := m.distance_to(to_screen(world.sites[i]["pos"]))
		if d < best:
			best = d
			_hover_site = i
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover_inc != null else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if sim == null:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var inc := _pick(ev.position)
		if inc != null:
			incident_clicked.emit(inc)
			accept_event()


func _pick(p: Vector2) -> Incident:
	var best: Incident = null
	var best_d := PICK_RADIUS
	for inc in sim.active:
		var d := p.distance_to(to_screen(inc.pos + inc.jitter))
		if d < best_d:
			best_d = d
			best = inc
	return best


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var r := map_rect()
	draw_rect(Rect2(Vector2.ZERO, size), Look.BG)
	_draw_grid(r)
	if _tex != null:
		draw_texture_rect(_tex, r, false, Color(1, 1, 1, 0.95))
	_draw_sweep(r)
	_draw_sites()
	if sim != null:
		for inc in sim.active:
			_draw_incident(inc)
		if selected != null and not selected.resolved:
			_draw_selection(selected)
	else:
		_draw_decor()
	_draw_effects(r)
	_draw_frame(r)


func _draw_grid(r: Rect2) -> void:
	var f := Look.font_body
	for i in 25:
		var x := r.position.x + r.size.x * i / 24.0
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(Look.GREEN, 0.09 if i % 6 == 0 else 0.04), 1.0)
		if i < 24:
			draw_string(f, Vector2(x + 3, r.position.y + 13), char(65 + i), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.GREEN, 0.22))
	for j in 16:
		var y := r.position.y + r.size.y * j / 15.0
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(Look.GREEN, 0.09 if j % 5 == 0 else 0.04), 1.0)
		if j > 0 and j < 15:
			draw_string(f, Vector2(r.position.x + 3, y - 3), "%02d" % (j + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.GREEN, 0.22))


func _draw_sweep(r: Rect2) -> void:
	var phase := fmod(_t / SWEEP_PERIOD, 1.0)
	var x := r.position.x + phase * r.size.x
	for i in 30:
		var xi := x - i * 5.0
		if xi < r.position.x:
			break
		draw_rect(Rect2(xi - 5.0, r.position.y, 5.0, r.size.y), Color(Look.GREEN, 0.07 * (1.0 - i / 30.0)))
	draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(Look.GREEN, 0.45), 2.0)


func _draw_sites() -> void:
	var f := Look.font_body
	for i in world.sites.size():
		var s := world.sites[i]
		var p := to_screen(s["pos"]).round()
		var st: int = s["state"]
		var col := SITE_COLOR
		if st == World.State.DAMAGED:
			col = Look.AMBER
		elif st == World.State.DESTROYED:
			col = Look.RED
		if st == World.State.DESTROYED:
			draw_circle(p, 11.0, Color(Look.RED_DIM, 0.35))
			draw_circle(p, 6.0, Color(0.05, 0.01, 0.0, 0.8))
		elif st == World.State.DAMAGED:
			draw_arc(p, 9.0, _t * 0.8, _t * 0.8 + TAU * 0.75, 16, Color(Look.AMBER, 0.55), 1.0)
			var puff := fmod(_t * 0.5 + i * 0.37, 1.0)
			draw_circle(p + Vector2(2, -6 - puff * 10.0), 2.0 + puff * 3.0, Color(Look.AMBER_DIM, 0.4 * (1.0 - puff)))
		_draw_site_icon(p, s["type"], col)
		if st == World.State.DESTROYED:
			draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), Look.RED, 2.0)
			draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), Look.RED, 2.0)
		if show_labels and (st != World.State.INTACT or i == _hover_site):
			var txt: String = s["name"]
			if i == _hover_site:
				txt += "  [%s] %s%s" % [s["country"], World.TYPE_LABEL[s["type"]], ["", " · DAMAGED", " · DESTROYED"][st]]
			draw_string(f, p + Vector2(9, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col if st != World.State.INTACT else Look.TEXT, 0.95))


func _draw_site_icon(p: Vector2, type: String, col: Color) -> void:
	match type:
		"city":
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), col, false, 1.0)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), col)
		"plant":
			draw_arc(p, 4.0, 0, TAU, 12, col, 1.0)
			for k in 3:
				draw_line(p, p + Vector2.from_angle(-PI / 2 + k * TAU / 3.0) * 7.0, col, 1.0)
		"silo":
			draw_polyline(PackedVector2Array([p + Vector2(0, -6), p + Vector2(5, 4), p + Vector2(-5, 4), p + Vector2(0, -6)]), col, 1.5)


func _draw_incident(inc: Incident) -> void:
	var p := to_screen(inc.pos + inc.jitter)
	var col := Look.AMBER
	if inc.filed:
		col = Color(Look.TEXT_DIM, 0.8)
	# Trail
	var n := inc.trail.size()
	for i in range(1, n):
		var a := float(i) / n
		draw_line(to_screen(inc.trail[i - 1]), to_screen(inc.trail[i]), Color(col, 0.08 + 0.4 * a), 1.5)
	if n > 0:
		draw_line(to_screen(inc.trail[n - 1]), p, Color(col, 0.5), 1.5)
	# Pulse
	if not inc.filed:
		var ph := fmod(_t * 0.9 + inc.seed_f, 1.0)
		draw_arc(p, 5.0 + 16.0 * ph, 0, TAU, 28, Color(col, 0.7 * (1.0 - ph)), 1.5)
	draw_arc(p, 6.0, 0, TAU, 20, Color(col, 0.9), 1.0)
	draw_circle(p, 3.0, col)
	var hot := inc == _hover_inc or inc == selected
	draw_string(Look.font_body, p + Vector2(10, -8), inc.code, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col, 1.0 if hot else 0.6))
	# Operations
	if inc.scanning > 0.0:
		var a0 := _t * 5.0
		draw_arc(p, 18.0, a0, a0 + 1.4, 16, Look.ALIEN, 2.0)
		draw_arc(p, 18.0, a0 + PI, a0 + PI + 1.4, 16, Look.ALIEN, 2.0)
		var sp := fmod(_t * 1.6, 1.0)
		draw_arc(p, 8.0 + 26.0 * sp, 0, TAU, 32, Color(Look.ALIEN, 0.5 * (1.0 - sp)), 1.0)
	if inc.ground_left > 0.0:
		var frac := 1.0 - inc.ground_left / maxf(inc.ground_total, 0.01)
		for k in 12:
			var a := _t * 0.6 + k * TAU / 12.0
			draw_arc(p, 24.0, a, a + 0.25, 4, Color(Look.GREEN, 0.5), 1.0)
		draw_arc(p, 27.0, -PI / 2, -PI / 2 + TAU * frac, 32, Look.GREEN, 2.0)
		draw_string(Look.font_body, p + Vector2(-24, 42), "GND %02ds" % int(ceil(inc.ground_left)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.GREEN)
	if inc.orbital_left >= 0.0:
		var k := clampf(inc.orbital_left / 1.2, 0.0, 1.0)
		var rad := 10.0 + 34.0 * k
		for q in 4:
			var d := Vector2.from_angle(q * PI / 2 + PI / 4 + _t * 2.0)
			draw_line(p + d * rad, p + d * (rad + 10.0), Look.WHITE, 2.0)
		var top := Vector2(p.x, map_rect().position.y)
		draw_dashed_line(top, p, Color(Look.ALIEN, 0.3 + 0.3 * sin(_t * 30.0)), 1.0, 6.0)


func _draw_selection(inc: Incident) -> void:
	var p := to_screen(inc.pos + inc.jitter)
	var s := 17.0 + 2.0 * sin(_t * 4.0)
	var c := Look.WHITE
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := p + Vector2(sx, sy) * s
			draw_line(corner, corner - Vector2(sx * 7, 0), c, 2.0)
			draw_line(corner, corner - Vector2(0, sy * 7), c, 2.0)
	if inc.is_moving():
		var v := inc.velocity.normalized()
		draw_dashed_line(p, p + v * 46.0, Color(Look.WHITE, 0.6), 1.0, 4.0)
		var t := IntelReport.projected_target(sim, inc)
		if t >= 0:
			var tp := to_screen(world.sites[t]["pos"])
			draw_dashed_line(p, tp, Color(Look.RED, 0.55), 1.0, 6.0)
			draw_arc(tp, 10.0 + 2.0 * sin(_t * 6.0), 0, TAU, 20, Look.RED, 1.5)
			var label := "PROJECTED: " + str(world.sites[t]["name"])
			var lw := Look.font_body.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var lp := tp + Vector2(12, 16)
			if lp.x + lw > map_rect().end.x - 4.0:
				lp.x = tp.x - 12.0 - lw
			draw_string(Look.font_body, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.RED)
	if inc.origin_site >= 0 and inc.is_moving():
		var op := to_screen(world.sites[inc.origin_site]["pos"])
		draw_arc(op, 8.0, 0, TAU, 16, Color(Look.TEXT_DIM, 0.6), 1.0)


func _draw_decor() -> void:
	for d in _decor:
		var p := to_screen(d["pos"] + d["drift"] * _t)
		var ph := fmod(_t * 0.6 + d["phase"], 1.0)
		draw_arc(p, 4.0 + 14.0 * ph, 0, TAU, 24, Color(Look.AMBER, 0.45 * (1.0 - ph)), 1.0)
		draw_circle(p, 2.5, Color(Look.AMBER, 0.6))


func _draw_effects(r: Rect2) -> void:
	var f := Look.font_bold
	for e in _effects:
		var k: float = e["t"] / e["dur"]
		var p := to_screen(e["pos"])
		match e["kind"]:
			"ping":
				draw_arc(p, 6.0 + 70.0 * k, 0, TAU, 48, Color(Look.AMBER, 0.6 * (1.0 - k)), 1.5)
				draw_arc(p, 6.0 + 40.0 * k, 0, TAU, 48, Color(Look.AMBER, 0.4 * (1.0 - k)), 1.0)
			"scanned":
				draw_arc(p, 30.0 * (1.0 - k) + 6.0, 0, TAU, 32, Color(Look.ALIEN, 1.0 - k), 2.0)
			"blast", "blast_big":
				var big: bool = e["kind"] == "blast_big"
				var rad := (70.0 if big else 36.0) * sqrt(k)
				if k < 0.12:
					draw_circle(p, rad * 1.3 + 6.0, Color(1.0, 0.95, 0.8, 0.9 * (1.0 - k / 0.12)))
				draw_circle(p, rad * 0.6, Color(Look.RED, 0.35 * (1.0 - k)))
				draw_arc(p, rad, 0, TAU, 48, Color(Look.AMBER, 0.9 * (1.0 - k)), 2.0)
				draw_arc(p, rad * 1.5, 0, TAU, 48, Color(Look.RED, 0.6 * (1.0 - k)), 1.0)
			"beam":
				var top := Vector2(p.x, r.position.y)
				var w := 8.0 * (1.0 - k)
				if k < 0.6:
					draw_line(top, p, Color(Look.ALIEN, 0.35 * (1.0 - k)), w * 3.0)
					draw_line(top, p, Color(Look.WHITE, 0.95 * (1.0 - k / 0.6)), maxf(w, 1.0))
				draw_arc(p, 6.0 + 60.0 * k, 0, TAU, 48, Color(Look.ALIEN, 0.9 * (1.0 - k)), 2.0)
				if k < 0.15:
					draw_circle(p, 14.0, Color(Look.WHITE, 1.0 - k / 0.15))
			"text":
				var a := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
				draw_string(f, p + Vector2(-40, -26 - 18.0 * k), e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(e["color"], a))


func _draw_frame(r: Rect2) -> void:
	var c := Color(Look.LINE_BRIGHT, 0.6)
	if alarm > 0.0:
		c = c.lerp(Look.RED, alarm * (0.5 + 0.5 * sin(_t * 6.0)))
	draw_rect(r, c, false, 1.0)
	var L := 18.0
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		draw_line(corner, corner + Vector2(L * sx, 0), Look.GREEN, 2.0)
		draw_line(corner, corner + Vector2(0, L * sy), Look.GREEN, 2.0)
	var f := Look.font_body
	var lx := r.position.x + 24.0
	var ly := r.end.y - 30.0
	for item in [["city", "URBAN CENTRE"], ["plant", "CIVIL REACTOR"], ["silo", "LAUNCH FACILITY"]]:
		_draw_site_icon(Vector2(lx + 4, ly - 4), item[0], SITE_COLOR)
		draw_string(f, Vector2(lx + 14, ly + 1), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.TEXT, 0.7))
		lx += 30.0 + f.get_string_size(item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if sim != null:
		draw_arc(Vector2(lx + 4, ly - 4), 5.0, 0, TAU, 16, Look.AMBER, 1.0)
		draw_circle(Vector2(lx + 4, ly - 4), 2.5, Look.AMBER)
		draw_string(f, Vector2(lx + 14, ly + 1), "UNIDENTIFIED SIGNAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.TEXT, 0.7))
	draw_string(f, Vector2(r.position.x + 24, r.end.y - 8), "SOL-3 · ASSET VIEW · PROJ EQR-2", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.GREEN, 0.45))
	var stamp := "SURVEILLANCE CYCLE %06d" % int(_t * 10.0)
	draw_string(f, Vector2(r.end.x - 250, r.end.y - 8), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.GREEN, 0.45))
