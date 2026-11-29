## Turns an incident's true state + intel level into what the operator is shown.
## Each field shows either the true profile or the incident's mimic profile,
## depending on the accuracy roll made at detection and after every scan.
class_name IntelReport
extends RefCounted

const K := Incident.Kind

const THERMAL := {
	K.FALSE_SIGNAL: ["NO COHERENT HEAT SOURCE", "DIFFUSE THERMAL NOISE", "INTERMITTENT GLARE"],
	K.PLANT: ["CORE HEAT ABOVE NORM", "COOLANT LOOP THERMAL SPIKE"],
	K.SRBM: ["FUEL VENTING OBSERVED", "LOW-ALTITUDE BOOST PLUME"],
	K.ICBM: ["SILO HATCH THERMAL BLOOM", "HIGH-ALTITUDE EXHAUST PLUME"],
}
const EMISSION := {
	K.FALSE_SIGNAL: ["INTERMITTENT ECHO", "FRAGMENTED CARRIER WAVE"],
	K.PLANT: ["CONTINUOUS GAMMA FLUX", "STEADY ISOTOPE DECAY"],
	K.SRBM: ["SHORT TELEMETRY BURSTS", "CLIPPED GUIDANCE CHATTER"],
	K.ICBM: ["ENCRYPTED GUIDANCE TELEMETRY", "LONG-RANGE GUIDANCE HANDSHAKE"],
}
# First-contact notes adapted from the original game's scan readouts.
const SUMMARY := {
	K.FALSE_SIGNAL: [
		"IRREGULAR SIGNAL PATTERN. SOURCE SIGNATURE DOES NOT MATCH KNOWN PROFILES.",
		"LOW-LEVEL RADIATION SPIKE. DATA COHERENCE BELOW ACCEPTABLE THRESHOLD.",
		"ANOMALOUS ACTIVITY. STRUCTURE OF EMISSION APPEARS FRAGMENTED.",
		"SIGNAL PRESENCE CONFIRMED. ORIGIN AND BEHAVIOUR REMAIN INCONSISTENT.",
	],
	K.PLANT: [
		"RADIATION SIGNATURE DETECTED. PROFILE MATCHES KNOWN REACTOR OUTPUT.",
		"CONTINUOUS RADIATION SOURCE. STRUCTURE ALIGNED WITH POWER GENERATION.",
		"PERSISTENT EMISSION. SOURCE CONSISTENT WITH CIVILIAN REACTOR SYSTEM.",
	],
	K.SRBM: [
		"COMPACT HIGH-ENERGY SOURCE. PROFILE SUGGESTS MOBILE ORIGIN.",
		"UNUSUAL ENERGY EMISSION. SIGNATURE CONSISTENT WITH SHORT-RANGE SYSTEM.",
	],
	K.ICBM: [
		"ANOMALOUS HIGH-ENERGY SIGNATURE. PATTERN EXCEEDS CIVILIAN THRESHOLDS.",
		"HIGH-INTENSITY SIGNAL. BEHAVIOUR OUTSIDE NORMAL PARAMETERS.",
		"ELEVATED RADIATION. STRUCTURE INDICATES POTENTIAL ESCALATION EVENT.",
	],
}
const CLASS_NAME := {
	K.FALSE_SIGNAL: "SENSOR ARTEFACT",
	K.PLANT: "CIVIL REACTOR EXCURSION",
	K.SRBM: "TACTICAL BALLISTIC LAUNCH",
	K.ICBM: "STRATEGIC BALLISTIC LAUNCH",
}
const COMPASS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]


static func shown_kind(inc: Incident, field: String) -> int:
	return inc.kind if inc.truth.get(field, true) else inc.mimic


## Index of the city shown as projected target, or -1.
static func projected_target(sim: Simulation, inc: Incident) -> int:
	if inc.intel < 1 or not inc.is_moving():
		return -1
	var truthful: bool = inc.truth.get("dest", true)
	if inc.is_missile() and truthful:
		return inc.target_site
	if not inc.is_missile() and truthful:
		return -1
	var cities := sim.world.indices_of_type("city", true)
	return cities[inc.flavor % cities.size()]


static func build(sim: Simulation, inc: Incident) -> Dictionary:
	var r := {}
	var a := sim.accuracy(inc)
	r["designation"] = inc.code
	r["contact"] = "T+%02d:%02d · %ds AGO" % [int(inc.detected_at) / 60, int(inc.detected_at) % 60, int(inc.age)]
	r["origin"] = sim.describe_origin(inc)
	r["grid"] = sim.world.grid_ref(inc.pos)
	var spd := inc.velocity.length()
	if not inc.is_moving():
		r["motion"] = "STATIONARY"
		r["velocity"] = "—"
		r["heading"] = "—"
	else:
		r["motion"] = "IN MOTION"
		var word := "LOW" if spd < 8.0 else ("MODERATE" if spd < 25.0 else "HIGH")
		r["velocity"] = "%s · %.1f MU/S" % [word, spd] if inc.intel >= 1 else word
		var ang := inc.velocity.angle()
		var deg := int(round(fposmod(rad_to_deg(ang) + 90.0, 360.0)))
		r["heading"] = "%s %03d°" % [COMPASS[int(round(fposmod(ang, TAU) / (TAU / 8.0))) % 8], deg]
	if not inc.is_moving():
		r["target"] = "N/A — NO DISPLACEMENT"
	elif inc.intel < 1:
		r["target"] = "INSUFFICIENT DATA — SCAN"
	else:
		var t := projected_target(sim, inc)
		r["target"] = "NO CONSISTENT TRAJECTORY" if t < 0 else "%s [%s]" % [sim.world.sites[t]["name"], sim.world.sites[t]["country"]]
	var trend := sim.radiation_trend(inc)
	r["radiation"] = "%.1f RAD · %s" % [inc.radiation_shown, ["FALLING", "STEADY", "RISING"][trend + 1]]
	r["radiation_trend"] = trend
	var tk := shown_kind(inc, "thermal")
	var tlist: Array = THERMAL[tk]
	if tk == K.SRBM or tk == K.ICBM:
		r["thermal"] = tlist[1 if inc.is_moving() else 0]
	else:
		r["thermal"] = tlist[inc.flavor % tlist.size()]
	var elist: Array = EMISSION[shown_kind(inc, "emission")]
	r["emission"] = elist[(inc.flavor >> 3) % elist.size()]
	var slist: Array = SUMMARY[shown_kind(inc, "summary")]
	r["summary"] = slist[(inc.flavor >> 5) % slist.size()]
	var level := "LOW" if a < 0.65 else ("MODERATE" if a < 0.85 else ("HIGH" if a < 0.97 else "CONFIRMED"))
	var bars := int(round(a * 10.0))
	r["confidence"] = "[%s%s] %s %d%%" % ["#".repeat(bars), "-".repeat(10 - bars), level, int(a * 100.0)]
	r["confidence_value"] = a
	r["scans"] = "%d / %d" % [inc.intel, sim.cfg.max_scans]
	if inc.intel >= 2:
		var says_threat := inc.is_threat() == bool(inc.truth.get("crit", true))
		if says_threat:
			var secs := _time_to_event(inc) if inc.is_threat() else 15.0 + float(inc.flavor % 20)
			r["estimate"] = "CRITICAL EVENT IN ~%ds" % int(secs)
		else:
			r["estimate"] = "NO CRITICAL EVENT PROJECTED"
	else:
		r["estimate"] = "REQUIRES 2 SCANS"
	if inc.intel >= 3:
		r["assessment"] = "PROBABLE " + CLASS_NAME[shown_kind(inc, "class")]
	else:
		r["assessment"] = "REQUIRES 3 SCANS"
	var ops: Array[String] = []
	if inc.scanning > 0.0:
		ops.append("ACTIVE SCAN · %.1fs" % inc.scanning)
	if inc.ground_left > 0.0:
		ops.append("GROUND TEAM DEPLOYED · %ds" % int(ceil(inc.ground_left)))
	if inc.orbital_left >= 0.0:
		ops.append("ORBITAL STRIKE · %.1fs" % inc.orbital_left)
	if inc.filed:
		ops.append("FILED: NO ACTION")
	r["operations"] = "NONE" if ops.is_empty() else " / ".join(ops)
	return r


static func _time_to_event(inc: Incident) -> float:
	if inc.kind == K.PLANT:
		return maxf(inc.timer, 0.0)
	var total := inc.origin_pos.distance_to(inc.target_pos)
	return maxf(inc.prelaunch, 0.0) + maxf(total - inc.travelled, 0.0) / maxf(inc.speed, 0.01)
