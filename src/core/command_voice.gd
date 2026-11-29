## Fleet Command's voice: turns simulation events into short transmissions,
## rate-limited so they read as correspondence rather than commentary.
class_name CommandVoice
extends RefCounted

const MIN_GAP := 9.0
const IDLE_AFTER := 38.0

const POOLS := {
	"start": [
		["OPERATOR, YOUR SHIFT HAS COMMENCED.", "SOL-3 REMAINS UNDER EVALUATION AS AN ACQUISITION.", "SIGNALS WILL APPEAR. MOST ARE NOTHING. SOME ARE NOT."],
	],
	"idle": [
		["PLEASE REMEMBER THAT THE PLANET IS NOT YET YOUR PROPERTY."],
		["REMINDER: OCEANS ARE CONSIDERED FIXTURES AND FITTINGS."],
		["THE FLEET THANKS YOU FOR YOUR CONTINUED ATTENTION.", "ATTENTION IS MANDATORY."],
		["ACQUISITION PAPERWORK IS 61% COMPLETE.", "PLEASE DO NOT ALTER THE ASSET FURTHER."],
		["LOCAL POPULATION REMAINS UNAWARE OF THE TRANSACTION.", "PLEASE KEEP IT THAT WAY."],
		["NOT EVERY SIGNAL REQUIRES A RESPONSE.", "NOT EVERY RESPONSE REQUIRES A SIGNAL."],
		["YOUR PERFORMANCE IS BEING MONITORED.", "THIS IS NOT A THREAT. IT IS A PROCEDURE."],
	],
	"first_damage": [
		["FIRST DAMAGE TO PLANETARY INFRASTRUCTURE REGISTERED.", "IT HAS BEEN ADDED TO YOUR FILE."],
	],
	"city_destroyed": [
		["OPERATOR, THE LOSS OF {site} IS UNACCEPTABLE.", "YOU WERE ASSIGNED TO PRESERVE THE ACQUISITION, NOT DEPRECIATE IT.", "YOUR PERFORMANCE IS BEING MONITORED."],
		["{site} HAS BEEN REMOVED FROM THE INVENTORY.", "ACQUISITION VALUE REVISED DOWNWARD."],
	],
	"plant_meltdown": [
		["REACTOR FAILURE AT {site} CONFIRMED.", "RADIOACTIVE REGIONS ARE PRICED ACCORDINGLY."],
		["CONTAINMENT FAILURE REGISTERED.", "THE SURROUNDING REAL ESTATE IS NOW LESS REAL."],
	],
	"srbm_impact": [
		["DETONATION AT {site}.", "LOCAL POPULATION LOSSES REMAIN WITHIN ACCEPTABLE LIMITS.", "FOR NOW."],
		["HUMAN HOSTILITY EXCEEDS ACCEPTABLE PARAMETERS.", "{site} HAS BEEN DAMAGED."],
	],
	"icbm_impact": [
		["STRATEGIC DETONATION AT {site}.", "THIS WAS PRECISELY THE KIND OF EVENT YOU WERE HIRED TO PREVENT."],
		["OPERATOR. {site}.", "WE HAVE NO FURTHER COMMENT AT THIS TIME."],
	],
	"orbital_unnecessary": [
		["UNNECESSARY ORBITAL INTERVENTION REGISTERED.", "THE HUMANS NOTICED."],
		["ORBITAL STRIKE AGAINST A NON-THREAT CONFIRMED.", "THE COST WILL BE DEDUCTED FROM YOUR ALLOCATION."],
	],
	"orbital_disproportionate": [
		["RESPONSE NOTED AS DISPROPORTIONATE.", "PLEASE SCALE FORCE TO THREAT. NOT TO MOOD."],
	],
	"orbital_success": [
		["STRATEGIC LAUNCH NEUTRALISED.", "ACQUISITION VALUE PRESERVED. THIS IS YOUR JOB."],
		["INTERCEPTION CONFIRMED. ADEQUATE."],
	],
	"ground_success": [
		["GROUND OPERATION CONCLUDED QUIETLY.", "QUIET IS PREFERRED."],
		["LOCAL INCIDENT RESOLVED WITHOUT FUSS.", "OPERATOR EFFICIENCY ACKNOWLEDGED."],
	],
	"ground_unnecessary": [
		["GROUND ASSETS DEPLOYED AGAINST NOTHING.", "NOTHING WAS UNHARMED."],
	],
	"ground_failed": [
		["GROUND ASSETS CANNOT CATCH BALLISTIC OBJECTS.", "THIS WAS IN THE MANUAL."],
	],
	"restraint": [
		["OPERATOR RESTRAINT ACKNOWLEDGED."],
		["SPURIOUS SIGNALS CORRECTLY IGNORED.", "THIS WILL NOT BE MENTIONED IN YOUR REVIEW. THAT IS A COMPLIMENT."],
	],
	"filed_wrong": [
		["A SIGNAL YOU FILED AS BENIGN HAS DETONATED.", "PLEASE REVIEW YOUR FILING CRITERIA."],
	],
	"retaliation": [
		["HUMAN DEFENSIVE POSTURE IS ESCALATING.", "THEY APPEAR TO OBJECT TO BEING SHOT AT FROM SPACE."],
		["YOUR INTERVENTION HAS BEEN INTERPRETED AS HOSTILE.", "CORRECTLY."],
	],
	"stability_low": [
		["HUMAN AGITATION RISING.", "PLEASE STOP AGITATING THEM."],
	],
	"stability_critical": [
		["HUMANITY IS APPROACHING HYSTERIA.", "FURTHER INTERVENTION WILL BE RECEIVED POORLY.", "BY THEM AND BY US."],
	],
	"stability_recovered": [
		["HUMAN COMPOSURE RESTORED TO TOLERABLE LEVELS.", "CARRY ON."],
	],
	"fleet": [
		["FLEET APPROACH {pct}% COMPLETE.", "PLEASE ENSURE THE PLANET IS IN THE CONDITION DESCRIBED IN THE BROCHURE."],
		["FLEET APPROACH {pct}% COMPLETE.", "THE BOARD HAS ASKED ABOUT YOU. WE SAID YOU WERE FINE."],
	],
	"viability": [
		["PLANETARY VIABILITY BELOW {value}%.", "ACQUISITION VALUE REVISED DOWNWARD."],
		["VIABILITY BELOW {value}%. THE BROCHURE WILL NEED AMENDING.", "SO MAY YOUR CONTRACT."],
	],
}

var _queue: Array[PackedStringArray] = []
var _gap := 2.0
var _idle := 0.0
var _last_used := {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func notify(name: String, data: Dictionary) -> void:
	var msg := compose(name, data)
	if msg.is_empty():
		return
	if _queue.size() >= 2:
		_queue.pop_front()
	_queue.append(msg)


## Returns the next transmission to show, or an empty array.
func update(dt: float) -> PackedStringArray:
	_gap -= dt
	_idle += dt
	if _gap > 0.0:
		return PackedStringArray()
	var msg := PackedStringArray()
	if not _queue.is_empty():
		msg = _queue.pop_front()
	elif _idle >= IDLE_AFTER:
		msg = compose("idle", {})
	if not msg.is_empty():
		_gap = MIN_GAP
		_idle = 0.0
	return msg


func compose(name: String, data: Dictionary) -> PackedStringArray:
	if not POOLS.has(name):
		return PackedStringArray()
	var pool: Array = POOLS[name]
	var pick := _rng.randi() % pool.size()
	if pool.size() > 1 and _last_used.get(name, -1) == pick:
		pick = (pick + 1) % pool.size()
	_last_used[name] = pick
	var out := PackedStringArray()
	for line in pool[pick]:
		out.append(String(line).format(data))
	return out
