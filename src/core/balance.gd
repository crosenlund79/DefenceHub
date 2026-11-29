## Every provisional gameplay number in one place, for playtest balancing.
## Distances/speeds are in map units (map width = SiteData.WORLD_WIDTH = 1000).
## Stability is both the intervention reserve and the human-composure dial; the
## cost/penalty/impact fields below are kept separate so a later Energy/Tension
## split only needs to route them to two meters instead of one.
class_name Balance
extends Resource

@export_group("Session")
@export var session_seconds := 300.0
@export var first_incident_delay := 4.0
@export var spawn_interval_start := 18.0
@export var spawn_interval_end := 10.0
@export var spawn_interval_jitter := 0.25
@export var max_active_incidents := 7
@export var icbm_unlock_progress := 0.15

@export_group("Stability")
@export var stability_start := 65.0
@export var stability_max := 100.0
@export var stability_regen := 0.45
@export var stability_regen_low_bonus := 0.4
@export var stability_low_threshold := 35.0
@export var stability_critical_threshold := 18.0

@export_group("Intervention costs (stability)")
@export var cost_scan := 3.0
@export var cost_ground := 8.0
@export var cost_orbital := 18.0

@export_group("Disruption penalties (stability)")
@export var penalty_orbital_false := 14.0
@export var penalty_orbital_plant := 6.0
@export var penalty_orbital_srbm := 4.0
@export var penalty_ground_false := 3.0
@export var reward_contained := 3.0

@export_group("Incident impacts (stability)")
@export var impact_plant := 8.0
@export var impact_srbm := 10.0
@export var impact_icbm := 20.0

@export_group("Escalation")
@export var retaliation_chance_orbital := 0.1
@export var retaliation_chance_low_stability := 0.3
@export var retaliation_chance_icbm_impact := 0.5
@export var low_stability_spawn_factor := 0.85
@export var salvo_chance_low_stability := 0.35
@export var low_stability_accuracy_penalty := 0.12
@export var weights_calm := {"false": 0.42, "plant": 0.28, "srbm": 0.22, "icbm": 0.08}
@export var weights_crisis := {"false": 0.30, "plant": 0.22, "srbm": 0.28, "icbm": 0.20}

@export_group("Incident behaviour")
@export var plant_countdown := Vector2(38.0, 48.0)
@export var missile_prelaunch := Vector2(4.0, 7.0)
@export var srbm_speed := 13.0
@export var srbm_range := Vector2(70.0, 260.0)
@export var icbm_speed := 42.0
@export var icbm_min_range := 320.0
@export var false_lifetime := Vector2(26.0, 40.0)
@export var false_drift_speed := Vector2(2.5, 6.0)
@export var false_moving_chance := 0.4

@export_group("Interventions")
@export var scan_duration := 2.5
@export var max_scans := 3
@export var intel_accuracy: Array[float] = [0.5, 0.75, 0.92, 0.99]
@export var ground_duration_static := 10.0
@export var ground_duration_moving := 7.0
@export var ground_max_target_speed := 20.0
@export var orbital_delay := 1.2
@export var orbital_collateral_radius := 9.0

@export_group("Planetary viability")
@export var viability_start := 100.0
@export var damage_city := 6.0
@export var damage_plant := 5.0
@export var damage_silo := 2.0
@export var icbm_blast_radius := 28.0
@export var fallout_radius := 45.0
