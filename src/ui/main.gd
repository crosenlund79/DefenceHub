## Root: owns audio and the CRT overlay, and swaps menu / operation / results screens.
extends Control

var audio: AudioDirector
var _screen: Control
var _crt: ColorRect


func _ready() -> void:
	Look.init()
	theme = Look.theme
	audio = AudioDirector.new()
	add_child(audio)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_crt = ColorRect.new()
	_crt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/ui/crt.gdshader")
	_crt.material = mat
	layer.add_child(_crt)
	show_menu()


func _process(_delta: float) -> void:
	var a := 0.0
	if _screen is GameScreen:
		a = (_screen as GameScreen).alarm
	(_crt.material as ShaderMaterial).set_shader_parameter("alarm", a)


func show_menu() -> void:
	var m := MainMenu.new()
	m.audio = audio
	m.start_requested.connect(show_game)
	m.exit_requested.connect(func(): get_tree().quit())
	_swap(m)
	audio.stop_ambience()
	audio.play_music("music_theme", -9.0)


func show_game() -> void:
	var g := GameScreen.new()
	g.audio = audio
	g.finished.connect(show_results)
	g.aborted.connect(show_menu)
	_swap(g)
	audio.stop_music()


func show_results(sim: Simulation) -> void:
	var r := ResultsScreen.new()
	r.sim = sim
	r.audio = audio
	r.restart_requested.connect(show_game)
	r.menu_requested.connect(show_menu)
	_swap(r)
	audio.stop_ambience()
	audio.play_music("music_theme", -12.0)


func _swap(next: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = next
	add_child(next)
	move_child(next, 0)
