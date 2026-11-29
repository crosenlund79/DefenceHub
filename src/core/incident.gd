## One tracked signal. Pure data; Simulation owns all behaviour.
class_name Incident
extends RefCounted

enum Kind { FALSE_SIGNAL, PLANT, SRBM, ICBM }

var id := 0
var code := ""
var kind: Kind = Kind.FALSE_SIGNAL
## The profile its misleading readings resemble.
var mimic: Kind = Kind.FALSE_SIGNAL
var pos := Vector2.ZERO
var origin_pos := Vector2.ZERO
var origin_site := -1
var target_site := -1
var target_pos := Vector2.ZERO
var speed := 0.0
var arc_height := 0.0
var travelled := 0.0
var prelaunch := 0.0
var timer := 0.0
var timer_total := 1.0
var age := 0.0
var detected_at := 0.0
var drift_dir := Vector2.ZERO
var seed_f := 0.0
var jitter := Vector2.ZERO
var trail: PackedVector2Array = PackedVector2Array()
var trail_clock := 0.0
var velocity := Vector2.ZERO

# Intelligence
var intel := 0
var truth := {}
var flavor := 0
var radiation_shown := 0.0
var radiation_history: Array[float] = []
var radiation_clock := 0.0

# Operations
var scanning := 0.0
var ground_left := 0.0
var ground_total := 0.0
var orbital_left := -1.0
var interventions := 0
var filed := false
var retaliation := false

var resolved := false
var outcome := ""


func is_threat() -> bool:
	return kind != Kind.FALSE_SIGNAL


func is_missile() -> bool:
	return kind == Kind.SRBM or kind == Kind.ICBM


func is_moving() -> bool:
	return velocity.length() > 0.05


func has_operation() -> bool:
	return scanning > 0.0 or ground_left > 0.0 or orbital_left >= 0.0
