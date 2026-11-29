## Post-operation review form beside the final state of the planet.
class_name ResultsScreen
extends Control

signal restart_requested
signal menu_requested

const STAMP_TEXT := ["APPROVED", "APPROVED*", "DEVALUED", "COMPROMISED", "UNACCEPTABLE"]

var sim: Simulation
var audio: AudioDirector


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Look.BG
	add_child(Look.place(bg, Rect2(0, 0, 1920, 1080)))
	var ev := sim.evaluate()
	var level: int = ev["level"]
	var level_col: Color = [Look.GREEN, Look.GREEN, Look.AMBER, Look.RED, Look.RED][level]

	var mp := Look.panel("POST-OPERATION ASSET SURVEY · SOL-3")
	add_child(Look.place(mp["panel"], Rect2(800, 40, 1080, 760)))
	var map := MapView.new()
	map.sim = null
	map.world = sim.world
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mp["body"].add_child(map)
	var legend := Look.label("INTACT: GREEN · DAMAGED: AMBER · DESTROYED: RED · HOVER A SITE FOR DETAILS", 14, Look.TEXT_DIM)
	mp["body"].add_child(legend)

	var fp := Look.panel("ACQUISITION READINESS REVIEW · FORM 9-D", Look.AMBER)
	add_child(Look.place(fp["panel"], Rect2(40, 40, 730, 1000)))
	var body: VBoxContainer = fp["body"]
	body.add_theme_constant_override("separation", 6)
	body.add_child(Look.label("SHIFT %s · OPERATOR 7/AC-114" % ("CONCLUDED ON FLEET ARRIVAL" if sim.end_reason == "fleet" else "TERMINATED: ASSET VIABILITY EXHAUSTED"), 14, Look.TEXT_DIM))
	var s := sim.stats
	var rows := [
		["FINAL PLANETARY VIABILITY", "%d%%" % int(round(sim.viability)), level_col],
		["FINAL STABILITY", "%d / %d" % [int(round(sim.stability)), int(sim.cfg.stability_max)], Look.TEXT],
		["SIGNALS DETECTED", str(s["detected"]), Look.TEXT],
		["INCIDENTS RESOLVED BY INTERVENTION", str(s["resolved"]), Look.TEXT],
		["SUCCESSFUL INTERVENTIONS", str(s["successful"]), Look.GREEN],
		["UNNECESSARY INTERVENTIONS", str(s["unnecessary"]), Look.AMBER if s["unnecessary"] > 0 else Look.TEXT],
		["DISPROPORTIONATE RESPONSES", str(s["disproportionate"]), Look.AMBER if s["disproportionate"] > 0 else Look.TEXT],
		["THREATS REACHING TARGET", str(s["impacts"]), Look.RED if s["impacts"] > 0 else Look.TEXT],
		["FALSE SIGNALS CORRECTLY IGNORED", str(s["restraint"]), Look.TEXT],
		["RETALIATIONS PROVOKED", str(s["retaliations"]), Look.AMBER if s["retaliations"] > 0 else Look.TEXT],
		["LOCATIONS DAMAGED", str(sim.world.count_state(World.State.DAMAGED)), Look.AMBER],
		["LOCATIONS DESTROYED", str(sim.world.count_state(World.State.DESTROYED)), Look.RED],
	]
	for r in rows:
		var h := HBoxContainer.new()
		var k := Look.label(r[0], 16, Look.TEXT_DIM)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)
		h.add_child(Look.label(r[1], 16, r[2], Look.font_bold))
		body.add_child(h)
		body.add_child(Look.rule(Color(Look.LINE, 0.5)))
	body.add_child(Control.new())
	body.add_child(Look.label("ACQUISITION ASSESSMENT", 14, Look.TEXT_DIM))
	var acq := Look.label(ev["acquisition"], 32, level_col, Look.font_bold)
	acq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(acq)
	body.add_child(Look.label("OPERATOR PERFORMANCE", 14, Look.TEXT_DIM))
	var op := Look.label(ev["operator"], 16, Look.TEXT, Look.font_bold)
	op.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(op)
	body.add_child(Look.label("REVIEWER REMARKS", 14, Look.TEXT_DIM))
	for line in ev["remarks"]:
		var l := Look.label("· " + line, 16, Look.ALIEN)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	body.add_child(btns)
	for d in [["RESTART OPERATION", func(): restart_requested.emit()], ["RETURN TO MAIN MENU", func(): menu_requested.emit()]]:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			if audio != null:
				audio.play("ui_click", -4.0)
			d[1].call())
		btns.add_child(b)

	var stamp := Look.label(STAMP_TEXT[level], 64, Color(level_col, 0.75), Look.font_title)
	stamp.add_theme_stylebox_override("normal", Look.box(Color(0, 0, 0, 0), Color(level_col, 0.75), 4, 12))
	add_child(Look.place(stamp, Rect2(1060, 840, 620, 110)))
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.pivot_offset = Vector2(310, 55)
	stamp.rotation = deg_to_rad(-6.0)
	var sig := Look.label("REVIEWED BY: ACQUISITIONS DIVISION · NO APPEAL PROCESS EXISTS", 14, Look.TEXT_DIM)
	add_child(Look.place(sig, Rect2(1000, 1010, 800, 20)))
