## Minimal headless test runner (no framework dependency for the prototype).
## Run: godot --headless --path . -s tests/run_tests.gd
extends SceneTree

var _failures := 0
var _count := 0


func _initialize() -> void:
	Look.init()
	for test in [
		"test_session_ends_on_fleet_arrival", "test_ground_contains_plant", "test_orbital_on_false_signal_is_unnecessary",
		"test_ground_cannot_catch_icbm", "test_icbm_impact_destroys_target_city", "test_ignoring_everything_is_costly",
		"test_intel_report_reveals_destination_after_scan", "test_resolver_fallback_when_missing",
		"test_resolver_override_precedence", "test_resolver_invalid_override_falls_back", "test_resolver_audio_formats",
		"test_resolver_default_root",
	]:
		call(test)
	print("%d checks, %d failed" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + what)


func quiet_sim(seed_value := 1) -> Simulation:
	var cfg := Balance.new()
	cfg.first_incident_delay = 1e9
	return Simulation.new(cfg, seed_value)


func run(sim: Simulation, seconds: float) -> void:
	var t := 0.0
	while t < seconds and not sim.is_over:
		sim.step(0.1)
		t += 0.1


# --- Simulation ------------------------------------------------------------------

func test_session_ends_on_fleet_arrival() -> void:
	var sim := quiet_sim()
	run(sim, 400.0)
	check(sim.is_over and sim.end_reason == "fleet", "session ends with fleet arrival")
	check(is_equal_approx(sim.viability, 100.0), "no incidents, no damage")
	check(sim.evaluate()["level"] == 0, "untouched planet is approved")


func test_ground_contains_plant() -> void:
	var sim := quiet_sim()
	var inc := sim.spawn(Incident.Kind.PLANT)
	var before := sim.stability
	check(sim.order_ground(inc) == "", "ground order accepted")
	check(is_equal_approx(sim.stability, before - sim.cfg.cost_ground), "ground cost deducted")
	run(sim, sim.cfg.ground_duration_static + 0.5)
	check(inc.resolved and inc.outcome == "contained", "plant contained by ground team")
	check(sim.stats["successful"] == 1 and sim.world.count_state(World.State.DAMAGED) == 0, "no damage after containment")


func test_orbital_on_false_signal_is_unnecessary() -> void:
	var sim := quiet_sim()
	var inc := sim.spawn(Incident.Kind.FALSE_SIGNAL)
	var before := sim.stability
	sim.order_orbital(inc)
	run(sim, 2.0)
	check(inc.resolved and sim.stats["unnecessary"] == 1, "orbital strike on false signal counted unnecessary")
	check(sim.stability < before - sim.cfg.cost_orbital, "disruption penalty applied on top of cost")


func test_ground_cannot_catch_icbm() -> void:
	var sim := quiet_sim(3)
	var inc := sim.spawn(Incident.Kind.ICBM)
	check(inc.kind == Incident.Kind.ICBM, "icbm spawned")
	run(sim, inc.prelaunch + 0.5)
	sim.order_ground(inc)
	run(sim, sim.cfg.ground_duration_moving + 0.2)
	check(sim.stats["failed"] == 1 or inc.outcome == "impact", "ground team cannot intercept a fast ICBM")


func test_icbm_impact_destroys_target_city() -> void:
	var sim := quiet_sim(5)
	var inc := sim.spawn(Incident.Kind.ICBM)
	var target := inc.target_site
	run(sim, 60.0)
	check(inc.outcome == "impact", "unattended ICBM reaches target")
	check(sim.world.sites[target]["state"] == World.State.DESTROYED, "target city destroyed and stays destroyed")
	check(sim.viability <= 100.0 - 2.0 * sim.cfg.damage_city, "viability reflects the loss")


func test_ignoring_everything_is_costly() -> void:
	var sim := Simulation.new(Balance.new(), 11)
	run(sim, 400.0)
	check(sim.is_over, "session concludes")
	check(sim.stats["impacts"] >= 5 and sim.viability < 60.0, "ignoring all signals damages the asset heavily")


func test_intel_report_reveals_destination_after_scan() -> void:
	var sim := quiet_sim(7)
	var inc := sim.spawn(Incident.Kind.SRBM)
	run(sim, inc.prelaunch + 1.0)
	check(IntelReport.build(sim, inc)["target"].begins_with("INSUFFICIENT"), "no destination before scanning")
	inc.intel = 1
	inc.truth["dest"] = true
	var name := str(sim.world.sites[inc.target_site]["name"])
	check(IntelReport.build(sim, inc)["target"].begins_with(name), "scanned missile shows its target")


# --- Asset resolver ------------------------------------------------------------------

func temp_root() -> String:
	var dir := OS.get_user_data_dir().path_join("test_custom_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(dir.path_join("graphics"))
	DirAccess.make_dir_recursive_absolute(dir.path_join("audio"))
	AssetResolver.override_root = dir
	AssetResolver.clear_cache()
	return dir


func test_resolver_fallback_when_missing() -> void:
	temp_root()
	var tex := AssetResolver.texture("world_map")
	check(tex != null and tex.get_size() == Vector2(1420, 887), "packaged template used without override")


func test_resolver_override_precedence() -> void:
	var dir := temp_root()
	var img := Image.create(16, 8, false, Image.FORMAT_RGBA8)
	img.save_png(dir.path_join("graphics/world_map.png"))
	var tex := AssetResolver.texture("world_map")
	check(tex != null and tex.get_size() == Vector2(16, 8), "custom/ override wins over template")


func test_resolver_invalid_override_falls_back() -> void:
	var dir := temp_root()
	var f := FileAccess.open(dir.path_join("graphics/world_map.png"), FileAccess.WRITE)
	f.store_string("not a png")
	f.close()
	var tex := AssetResolver.texture("world_map")
	check(tex != null and tex.get_size() == Vector2(1420, 887), "invalid override falls back to template")


func test_resolver_audio_formats() -> void:
	var dir := temp_root()
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://assets/audio/template_ambience.ogg"), dir.path_join("audio/ambience.ogg"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://assets/audio/template_ui_click.wav"), dir.path_join("audio/ui_click.wav"))
	var ogg := AssetResolver.audio("ambience")
	var wav := AssetResolver.audio("ui_click")
	check(ogg is AudioStreamOggVorbis and ogg.resource_path == "", "OGG override loaded at runtime")
	check(wav is AudioStreamWAV and wav.resource_path == "", "WAV override loaded at runtime")
	check(AssetResolver.audio("explosion") != null, "missing audio override falls back to template")


func test_resolver_default_root() -> void:
	AssetResolver.override_root = ""
	check(AssetResolver.root() == ProjectSettings.globalize_path("res://custom"), "project custom/ folder used outside exports")
	AssetResolver.clear_cache()
