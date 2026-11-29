## Small custom-drawn instruments shared by the screens.
class_name Widgets
extends RefCounted


## Segmented instrument bar with title, value readout and loss flash.
class Meter extends Control:
	var title := ""
	var subtitle := ""
	var value := 0.0
	var max_value := 100.0
	var segments := 40
	var bands := true
	var fixed_color := Look.GREEN
	var value_text := ""
	var _shown := -1.0
	var _flash := 0.0
	var _lost_from := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(200, 48)

	func set_value(v: float) -> void:
		if _shown >= 0.0 and v < _shown - 0.5:
			_lost_from = _shown if _flash <= 0.0 else maxf(_lost_from, _shown)
			_flash = 0.7
		value = v
		_shown = v

	func color_for(v: float) -> Color:
		if not bands:
			return fixed_color
		var f := v / max_value
		if f > 0.6:
			return Look.GREEN
		if f > 0.3:
			return Look.AMBER
		return Look.RED

	func _process(delta: float) -> void:
		if _flash > 0.0:
			_flash -= delta
			if _flash <= 0.0:
				_lost_from = 0.0
		queue_redraw()

	func _draw() -> void:
		var f := Look.font_bold
		var col := color_for(value)
		draw_string(f, Vector2(0, 14), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Look.TEXT)
		var vt := value_text if value_text != "" else "%d" % int(round(value))
		draw_string(f, Vector2(0, 14), vt, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 16, col)
		if subtitle != "":
			draw_string(Look.font_body, Vector2(0, size.y), subtitle, HORIZONTAL_ALIGNMENT_LEFT, size.x, 14, Look.TEXT_DIM)
		var top := 20.0
		var h := size.y - top - (16.0 if subtitle != "" else 0.0)
		var gap := 2.0
		var w := (size.x - gap * (segments - 1)) / segments
		var filled := int(round(value / max_value * segments))
		var lost := int(round(_lost_from / max_value * segments)) if _flash > 0.0 else 0
		for i in segments:
			var r := Rect2(i * (w + gap), top, w, h)
			if i < filled:
				draw_rect(r, col)
			elif i < lost:
				draw_rect(r, Color(Look.RED, 0.4 + 0.6 * absf(sin(_flash * 18.0))))
			else:
				draw_rect(r, Color(col, 0.12))


## The operator's employer: a stylised alien insignia.
class Insignia extends Control:
	var color := Look.GREEN
	var spin := 0.15
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_arc(c, r, 0, TAU, 48, Color(color, 0.85), maxf(1.0, r * 0.06))
		for i in 12:
			var a := _t * spin + i * TAU / 12.0
			var d := Vector2.from_angle(a)
			draw_line(c + d * r * 0.86, c + d * r * (0.78 if i % 3 else 0.68), Color(color, 0.6), 1.0)
		var tri := PackedVector2Array()
		for i in 3:
			tri.append(c + Vector2.from_angle(-PI / 2 + i * TAU / 3.0) * r * 0.62)
		tri.append(tri[0])
		draw_polyline(tri, color, maxf(1.0, r * 0.05))
		var blink := 1.0 if fmod(_t, 4.0) > 0.12 else 0.2
		draw_circle(c + Vector2(0, r * 0.05), r * 0.16, Color(Look.AMBER, blink))
		draw_circle(c + Vector2(0, r * 0.05), r * 0.06, Color(Look.BG, blink))
