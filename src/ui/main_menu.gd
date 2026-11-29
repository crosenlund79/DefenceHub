## Title terminal over a live (decorative) surveillance map.
class_name MainMenu
extends Control

signal start_requested
signal exit_requested

const MEMO := """[color=#{amber}]MEMO 7/AC-114[/color]  TO: SURVEILLANCE OPERATOR
[color=#{dim}]RE: SOL-3 ("EARTH") — PRE-ACQUISITION CUSTODY[/color]

The fleet arrives in five minutes. Until then the planet is an asset under management, and you are responsible for its condition.

The inhabitants occasionally attempt to damage it. Signals will appear on the map. [color=#{amber}]Most are nothing. Some are not.[/color] Watch where they start, how they move and what the sensors say.

[color=#{green}]SCAN[/color] improves intelligence.  [color=#{green}]GROUND[/color] teams are cheap and quiet, but slow.
[color=#{green}]ORBITAL[/color] strikes are immediate, expensive and noticed.
[color=#{green}]DOING NOTHING[/color] is permitted. Being wrong is noted.

Stability pays for every intervention and measures how calm the humans are. Spend it carelessly and they become difficult.

[color=#{dim}][1] SCAN  [2] GROUND  [3] ORBITAL  [4] FILE  ·  [TAB] NEXT TRACK  ·  [ESC] SUSPEND[/color]"""

var audio: AudioDirector


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map := MapView.new()
	map.show_labels = false
	map.decorative = true
	add_child(Look.place(map, Rect2(0, 0, 1920, 1080)))
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.02, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Look.place(shade, Rect2(0, 0, 1920, 1080)))

	var p := Look.panel("")
	p["panel"].add_theme_stylebox_override("panel", Look.box(Color(0.02, 0.045, 0.035, 0.93), Look.LINE_BRIGHT, 1, 28))
	add_child(Look.place(p["panel"], Rect2(120, 170, 760, 740)))
	var body: VBoxContainer = p["body"]
	body.add_theme_constant_override("separation", 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	body.add_child(head)
	var ins := Widgets.Insignia.new()
	ins.custom_minimum_size = Vector2(112, 112)
	head.add_child(ins)
	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(titles)
	titles.add_child(Look.label("DEFENCEHUB", 64, Look.GREEN, Look.font_title))
	titles.add_child(Look.label("EARTH ACQUISITION READINESS PROGRAMME", 16, Look.AMBER, Look.font_bold))
	body.add_child(Look.rule(Look.LINE_BRIGHT))
	var memo := RichTextLabel.new()
	memo.bbcode_enabled = true
	memo.fit_content = true
	memo.scroll_active = false
	memo.text = MEMO.format({"amber": Look.hex(Look.AMBER), "dim": Look.hex(Look.TEXT_DIM), "green": Look.hex(Look.GREEN)})
	body.add_child(memo)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	for d in [["START OPERATION", func(): start_requested.emit()], ["EXIT", func(): exit_requested.emit()]]:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(0, 48)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			if audio != null:
				audio.play("ui_click", -4.0)
			d[1].call())
		body.add_child(b)
	body.add_child(Look.label("TERMINAL 7/AC-114 · PROTOTYPE 0.1 · ALL OBSERVATIONS ARE THE PROPERTY OF THE FLEET", 14, Look.TEXT_DIM))
	var tag := Look.label("PRESERVE THE ASSET.", 16, Color(Look.ALIEN, 0.8), Look.font_bold)
	add_child(Look.place(tag, Rect2(1500, 1030, 400, 24)))
