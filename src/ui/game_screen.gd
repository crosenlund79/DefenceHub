## The operator console: wires one Simulation to the map, panels and audio.
class_name GameScreen
extends Control

signal finished(sim: Simulation)
signal aborted

const FIELD_ROWS := [
	["OBSERVED BEHAVIOUR", ""],
	["origin", "ORIGIN"], ["grid", "GRID"], ["motion", "MOTION"], ["velocity", "VELOCITY"],
	["heading", "HEADING"], ["target", "PROJECTED"],
	["SENSOR READINGS", ""],
	["radiation", "RADIATION"], ["thermal", "THERMAL"], ["emission", "EMISSION"], ["summary", "NOTE"],
	["ANALYSIS", ""],
	["confidence", "CONFIDENCE"], ["scans", "SCANS"], ["estimate", "ESTIMATE"], ["assessment", "ANALYST"],
	["OPERATIONS", ""],
	["operations", "STATUS"],
]

var audio: AudioDirector
var sim: Simulation
var voice := CommandVoice.new()
var map: MapView
var selected: Incident
var paused := false
var alarm := 0.0

var _end_timer := -1.0
var _ping_clock := 2.0
var _fleet: Widgets.Meter
var _stab: Widgets.Meter
var _via: Widgets.Meter
var _status: Label
var _eta: Label
var _agitation: Label
var _damage: Label
var _tx_title: Label
var _tx_text: RichTextLabel
var _tx_chars := 0.0
var _tx_blink := 0.0
var _log: RichTextLabel
var _tracks: VBoxContainer
var _tracks_title: Label
var _track_buttons := {}
var _fields := {}
var _designation: Label
var _contact: Label
var _detail_box: VBoxContainer
var _detail_empty: Label
var _actions_title: Label
var _btn := {}
var _feedback: Label
var _feedback_t := 0.0
var _pause_layer: Control
var _end_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sim = Simulation.new()
	_build()
	map.bind(sim)
	sim.incident_spawned.connect(_on_spawned)
	sim.incident_resolved.connect(_on_resolved)
	sim.scan_completed.connect(func(_i): _sfx("scan_complete", -6.0))
	sim.ground_dispatched.connect(func(_i): _sfx("ground_dispatch", -4.0))
	sim.orbital_ordered.connect(func(_i): _sfx("orbital_strike", -2.0))
	sim.launched.connect(func(_i): _sfx("radar_ping", -10.0, 0.8))
	sim.explosion.connect(func(_p, big): _sfx("explosion", 0.0 if big else -5.0, 0.8 if big else 1.0, 0.2))
	sim.logged.connect(_log_line)
	sim.event.connect(_on_event)
	sim.ended.connect(_on_ended)
	sim.start()
	if audio != null:
		audio.play_ambience("ambience", -12.0)


# --- Layout ------------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Look.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_top()
	_build_left()
	_build_center()
	_build_right()
	_build_pause()


func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Look.box(Color(0.02, 0.045, 0.035, 0.98), Look.LINE, 1, 0))
	add_child(Look.place(bar, Rect2(0, 0, 1920, 64)))
	var ins := Widgets.Insignia.new()
	add_child(Look.place(ins, Rect2(16, 8, 48, 48)))
	add_child(Look.place(Look.label("DEFENCEHUB", 32, Look.GREEN, Look.font_title), Rect2(76, 4, 400, 36)))
	add_child(Look.place(Look.label("ACQUISITION READINESS TERMINAL · OPERATOR 7/AC-114 · SECTOR SOL-3", 14, Look.TEXT_DIM), Rect2(78, 40, 560, 18)))
	_fleet = Widgets.Meter.new()
	_fleet.title = "FLEET ARRIVAL"
	_fleet.bands = false
	_fleet.fixed_color = Look.ALIEN
	_fleet.segments = 50
	add_child(Look.place(_fleet, Rect2(640, 8, 620, 46)))
	add_child(Look.place(Look.label("OPERATIONAL STATUS", 14, Look.TEXT_DIM), Rect2(1300, 8, 300, 18)))
	_status = Look.label("NOMINAL", 16, Look.GREEN, Look.font_bold)
	add_child(Look.place(_status, Rect2(1300, 28, 330, 30)))
	add_child(Look.place(Look.label("ACQUISITION IN", 14, Look.TEXT_DIM), Rect2(1660, 8, 240, 18)))
	_eta = Look.label("T-05:00", 32, Look.AMBER, Look.font_title)
	add_child(Look.place(_eta, Rect2(1660, 22, 250, 40)))


func _build_left() -> void:
	var tx := Look.panel("FLEET COMMAND // TRANSMISSIONS", Look.ALIEN)
	add_child(Look.place(tx["panel"], Rect2(12, 76, 360, 300)))
	_tx_title = tx["title"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tx["body"].add_child(row)
	var ins := Widgets.Insignia.new()
	ins.color = Look.ALIEN
	ins.custom_minimum_size = Vector2(40, 40)
	ins.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(ins)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(Look.label("FROM: ACQUISITIONS DIV. / FLEET ADMIN", 14, Color(Look.ALIEN, 0.7)))
	_tx_text = RichTextLabel.new()
	_tx_text.bbcode_enabled = true
	_tx_text.scroll_active = false
	_tx_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tx_text.add_theme_color_override("default_color", Look.ALIEN)
	col.add_child(_tx_text)

	var lg := Look.panel("EVENT LOG")
	add_child(Look.place(lg["panel"], Rect2(12, 388, 360, 680)))
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	lg["body"].add_child(_log)


func _build_center() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.box(Look.BG, Look.LINE, 1, 4))
	add_child(Look.place(frame, Rect2(384, 76, 1152, 724)))
	map = MapView.new()
	map.sim = sim
	map.incident_clicked.connect(_select)
	frame.add_child(map)
	_end_label = Look.label("", 32, Look.AMBER, Look.font_title)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.visible = false
	add_child(Look.place(_end_label, Rect2(384, 400, 1152, 80)))

	var con := Look.panel("OPERATIONS CONSOLE")
	add_child(Look.place(con["panel"], Rect2(384, 812, 1152, 256)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	con["body"].add_child(row)
	var meters := VBoxContainer.new()
	meters.custom_minimum_size = Vector2(520, 0)
	meters.add_theme_constant_override("separation", 8)
	row.add_child(meters)
	_stab = Widgets.Meter.new()
	_stab.title = "STABILITY"
	_stab.subtitle = "INTERVENTION RESERVE · HUMAN COMPOSURE"
	_stab.custom_minimum_size = Vector2(520, 62)
	meters.add_child(_stab)
	_agitation = Look.label("", 14, Look.TEXT_DIM)
	meters.add_child(_agitation)
	_via = Widgets.Meter.new()
	_via.title = "PLANETARY VIABILITY"
	_via.custom_minimum_size = Vector2(520, 44)
	meters.add_child(_via)
	_damage = Look.label("", 14, Look.TEXT_DIM)
	meters.add_child(_damage)

	var acts := VBoxContainer.new()
	acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_theme_constant_override("separation", 6)
	row.add_child(acts)
	_actions_title = Look.label("RESPONSE OPTIONS — NO TRACK SELECTED", 16, Look.TEXT, Look.font_bold)
	acts.add_child(_actions_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	acts.add_child(grid)
	var c := sim.cfg
	var defs := [
		["scan", "[1] ACTIVE SCAN", "-%d STB · %.1fs · IMPROVES INTELLIGENCE" % [c.cost_scan, c.scan_duration]],
		["ground", "[2] GROUND INTERVENTION", "-%d STB · %d-%ds · QUIET, SLOW" % [c.cost_ground, c.ground_duration_moving, c.ground_duration_static]],
		["orbital", "[3] ORBITAL INTERVENTION", "-%d STB · IMMEDIATE · NOTICED" % c.cost_orbital],
		["file", "[4] FILE: NO ACTION", "FREE · MARK AS REVIEWED · RESTRAINT"],
	]
	for d in defs:
		var b := Button.new()
		b.text = "%s\n%s" % [d[1], d[2]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(290, 60)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_act.bind(d[0]))
		grid.add_child(b)
		_btn[d[0]] = b
	_feedback = Look.label("", 14, Look.RED)
	acts.add_child(_feedback)


func _build_right() -> void:
	var tr := Look.panel("ACTIVE TRACKS")
	add_child(Look.place(tr["panel"], Rect2(1548, 76, 360, 236)))
	_tracks_title = tr["title"]
	_tracks = VBoxContainer.new()
	_tracks.add_theme_constant_override("separation", 2)
	tr["body"].add_child(_tracks)

	var dp := Look.panel("TRACK ANALYSIS")
	add_child(Look.place(dp["panel"], Rect2(1548, 324, 360, 744)))
	_detail_empty = Look.label("NO TRACK SELECTED.\n\nCLICK A SIGNAL ON THE MAP\nOR PRESS [TAB] TO CYCLE TRACKS.", 16, Look.TEXT_DIM)
	dp["body"].add_child(_detail_empty)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 3)
	_detail_box.visible = false
	dp["body"].add_child(_detail_box)
	_designation = Look.label("", 32, Look.AMBER, Look.font_title)
	_detail_box.add_child(_designation)
	_contact = Look.label("", 14, Look.TEXT_DIM)
	_detail_box.add_child(_contact)
	for row_def in FIELD_ROWS:
		if row_def[1] == "":
			var h := Look.label(row_def[0], 14, Look.AMBER_DIM, Look.font_bold)
			_detail_box.add_child(Control.new())
			_detail_box.add_child(h)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var k := Look.label(row_def[1], 14, Look.TEXT_DIM)
		k.custom_minimum_size = Vector2(92, 0)
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(k)
		var v := Look.label("", 16, Look.TEXT)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		_detail_box.add_child(row)
		_fields[row_def[0]] = v


func _build_pause() -> void:
	_pause_layer = Control.new()
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.visible = false
	add_child(_pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0.02, 0.01, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var p := Look.panel("OPERATION SUSPENDED", Look.AMBER)
	_pause_layer.add_child(Look.place(p["panel"], Rect2(760, 400, 400, 230)))
	p["body"].add_child(Look.label("SURVEILLANCE IS PAUSED.\nTHE HUMANS ARE NOT.", 16, Look.TEXT_DIM))
	for d in [["RESUME OPERATION  [ESC]", _toggle_pause], ["ABANDON SHIFT", func(): aborted.emit()]]:
		var b := Button.new()
		b.text = d[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(d[1])
		p["body"].add_child(b)


# --- Frame update --------------------------------------------------------------

func _process(delta: float) -> void:
	if not paused:
		sim.step(delta)
	var msg := voice.update(delta) if not paused else PackedStringArray()
	if not msg.is_empty():
		_show_transmission(msg)
	_tx_chars += delta * 55.0
	_tx_text.visible_characters = int(_tx_chars)
	_tx_blink = maxf(_tx_blink - delta, 0.0)
	if _tx_blink > 0.0:
		_tx_title.text = "> INCOMING TRANSMISSION" if fmod(_tx_blink, 0.5) > 0.25 else "  INCOMING TRANSMISSION"
	else:
		_tx_title.text = "FLEET COMMAND // TRANSMISSIONS"
	_ping_clock -= delta
	if _ping_clock <= 0.0:
		_ping_clock = MapView.SWEEP_PERIOD
		_sfx("radar_ping", -20.0)
	_feedback_t -= delta
	if _feedback_t <= 0.0:
		_feedback.text = ""
	_update_hud()
	_update_tracks()
	_update_detail()
	if _end_timer >= 0.0:
		_end_timer -= delta
		if _end_timer < 0.0:
			finished.emit(sim)


func _update_hud() -> void:
	var c := sim.cfg
	_fleet.set_value(sim.progress() * 100.0)
	_fleet.value_text = "%d%%" % int(sim.progress() * 100.0)
	_eta.text = "T-" + Look.clock(sim.time_left())
	_stab.max_value = c.stability_max
	_stab.set_value(sim.stability)
	_via.max_value = c.viability_start
	_via.set_value(sim.viability)
	var band := sim.stability_band()
	var band_col: Color = [Look.GREEN, Look.AMBER, Look.AMBER, Look.RED][band]
	_agitation.text = "HUMAN AGITATION INDEX: %s · ESCALATION %d%%" % [sim.agitation_label(), int(sim.escalation() * 100.0)]
	_agitation.add_theme_color_override("font_color", band_col if band > 0 else Look.TEXT_DIM)
	_damage.text = "SITES DAMAGED: %d · DESTROYED: %d · THREATS REACHING TARGET: %d" % [
		sim.world.count_state(World.State.DAMAGED), sim.world.count_state(World.State.DESTROYED), sim.stats["impacts"]]
	var status: String = ["NOMINAL", "ELEVATED", "SEVERE", "CRITICAL"][band]
	var threat_close := false
	for inc in sim.active:
		if inc.is_moving() and inc.is_missile():
			threat_close = true
	if band == 0 and (threat_close or sim.active.size() >= 4):
		status = "ELEVATED"
	_status.text = "%s · %d TRACK%s" % [status, sim.active.size(), "" if sim.active.size() == 1 else "S"]
	_status.add_theme_color_override("font_color", {"NOMINAL": Look.GREEN, "ELEVATED": Look.AMBER, "SEVERE": Look.AMBER, "CRITICAL": Look.RED}[status])
	alarm = lerpf(alarm, [0.0, 0.0, 0.35, 1.0][band], 0.05)
	map.alarm = alarm


func _update_tracks() -> void:
	_tracks_title.text = "ACTIVE TRACKS (%d)" % sim.active.size()
	for inc in sim.active:
		var b: Button = _track_buttons.get(inc.id)
		if b == null:
			continue
		var tag := ""
		if inc.orbital_left >= 0.0:
			tag = "ORB"
		elif inc.ground_left > 0.0:
			tag = "GND"
		elif inc.scanning > 0.0:
			tag = "SCN"
		elif inc.filed:
			tag = "FILED"
		var sel := inc == selected
		b.text = "%s %s  %s  INT %d  %s" % ["»" if sel else " ", inc.code, Look.clock(inc.age), inc.intel, tag]
		b.add_theme_color_override("font_color", Look.WHITE if sel else (Look.TEXT_DIM if inc.filed else Look.AMBER))


func _update_detail() -> void:
	var has := selected != null and not selected.resolved
	_detail_empty.visible = not has
	_detail_box.visible = has
	for k in _btn:
		_btn[k].disabled = not has
	if not has:
		_actions_title.text = "RESPONSE OPTIONS — NO TRACK SELECTED"
		return
	var inc := selected
	var c := sim.cfg
	_actions_title.text = "RESPONSE OPTIONS — %s" % inc.code
	var rep := IntelReport.build(sim, inc)
	_designation.text = inc.code
	_contact.text = "FIRST CONTACT " + rep["contact"]
	for k in _fields:
		_fields[k].text = str(rep.get(k, ""))
	var trend: int = rep["radiation_trend"]
	_fields["radiation"].add_theme_color_override("font_color", Look.AMBER if trend > 0 else Look.TEXT)
	var conf: float = rep["confidence_value"]
	_fields["confidence"].add_theme_color_override("font_color", Look.RED if conf < 0.65 else (Look.AMBER if conf < 0.85 else Look.GREEN))
	_fields["operations"].add_theme_color_override("font_color", Look.TEXT if rep["operations"] == "NONE" else Look.GREEN)
	var orbital_pending := inc.orbital_left >= 0.0
	_btn["scan"].disabled = inc.scanning > 0.0 or inc.intel >= c.max_scans or orbital_pending or sim.stability < c.cost_scan
	_btn["ground"].disabled = inc.ground_left > 0.0 or orbital_pending or sim.stability < c.cost_ground
	_btn["orbital"].disabled = orbital_pending or sim.stability < c.cost_orbital
	_btn["file"].disabled = inc.ground_left > 0.0 or orbital_pending
	_btn["file"].text = "[4] %s\nFREE · MARK AS REVIEWED · RESTRAINT" % ("RETURN TO REVIEW" if inc.filed else "FILE: NO ACTION")


# --- Interaction ---------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var key: int = ev.keycode
	if key == KEY_ESCAPE:
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused or sim.is_over:
		return
	match key:
		KEY_1, KEY_Q:
			_act("scan")
		KEY_2, KEY_W:
			_act("ground")
		KEY_3, KEY_E:
			_act("orbital")
		KEY_4, KEY_R:
			_act("file")
		KEY_TAB:
			_cycle(-1 if ev.shift_pressed else 1)
		_:
			return
	get_viewport().set_input_as_handled()


func _act(what: String) -> void:
	if paused:
		return
	var err := ""
	match what:
		"scan":
			err = sim.order_scan(selected)
			if err == "":
				_sfx("scan", -8.0)
		"ground":
			err = sim.order_ground(selected)
		"orbital":
			err = sim.order_orbital(selected)
		"file":
			err = sim.toggle_filed(selected)
			if err == "":
				_sfx("ui_click", -6.0)
	if err != "":
		_feedback.text = "REQUEST DENIED: " + err
		_feedback_t = 2.5
		_sfx("ui_error", -8.0)


func _select(inc: Incident) -> void:
	if inc == selected:
		return
	selected = inc
	map.selected = inc
	_sfx("ui_click", -8.0)


func _cycle(dir: int) -> void:
	if sim.active.is_empty():
		return
	var i := sim.active.find(selected)
	i = 0 if i < 0 else posmod(i + dir, sim.active.size())
	_select(sim.active[i])


func _toggle_pause() -> void:
	if sim.is_over:
		return
	paused = not paused
	_pause_layer.visible = paused
	_sfx("ui_click", -6.0)


func _on_spawned(inc: Incident) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 22)
	b.pressed.connect(func(): _select(inc))
	_tracks.add_child(b)
	_track_buttons[inc.id] = b
	_sfx("signal_new", -6.0)


func _on_resolved(inc: Incident) -> void:
	var b: Button = _track_buttons.get(inc.id)
	if b != null:
		b.queue_free()
		_track_buttons.erase(inc.id)
	if inc == selected:
		selected = null
		map.selected = null


func _on_event(name: String, data: Dictionary) -> void:
	voice.notify(name, data)
	if name in ["stability_critical", "icbm_impact", "city_destroyed"]:
		_sfx("warning", -8.0, 1.0, 1.0)


func _on_ended(reason: String) -> void:
	_end_timer = 4.0
	selected = null
	map.selected = null
	_end_label.text = "FLEET IN ORBIT\nSHIFT CONCLUDED" if reason == "fleet" else "ASSET LOST\nSHIFT TERMINATED"
	_end_label.add_theme_color_override("font_color", Look.ALIEN if reason == "fleet" else Look.RED)
	_end_label.visible = true
	_show_transmission(PackedStringArray(["OPERATOR, YOUR SHIFT HAS ENDED.", "PLEASE REMAIN AT YOUR STATION FOR PERFORMANCE REVIEW."]))


func _show_transmission(lines: PackedStringArray) -> void:
	_tx_text.text = "\n".join(lines) + "\n\n[color=#%s]— EOM —[/color]" % Look.hex(Color(Look.ALIEN, 0.5))
	_tx_chars = 0.0
	_tx_blink = 2.0
	_sfx("transmission", -8.0)


func _log_line(text: String, level: int) -> void:
	var col: Color = [Look.TEXT_DIM, Look.TEXT, Look.AMBER, Look.RED][level]
	_log.append_text("[color=#%s]%s[/color] [color=#%s]%s[/color]\n" % [Look.hex(Look.GREEN_DIM), Look.clock(sim.time), Look.hex(col), text])


func _sfx(name: String, db := 0.0, pitch := 1.0, gap := 0.08) -> void:
	if audio != null:
		audio.play(name, db, pitch, gap)
