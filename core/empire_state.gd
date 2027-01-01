class_name EmpireState
extends RefCounted
## Idle empire state: shared wallet, unlocked businesses, stored coins and
## incidents. Production only advances up to a storage cap or an incident.
## State lives under SaveManager.data["empire"].

const CONFIG_PATH := "res://data/empire.json"
const SAVE_KEY := "empire"
const EPSILON := 0.0001

static var _config_cache: Dictionary = {}

var save_manager: Node
var data: Dictionary
var config: Dictionary


func _init(save_mgr: Node, now: float = -1.0) -> void:
	save_manager = save_mgr
	config = load_config()
	_ensure_state(_resolve_time(now))


static func load_config() -> Dictionary:
	if _config_cache.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_config_cache = parsed
	return _config_cache


static func _time_now() -> float:
	return Time.get_unix_time_from_system()


func _resolve_time(now: float) -> float:
	if now >= 0.0:
		return now
	return _time_now()


func _ensure_state(now: float) -> void:
	if not (save_manager.data.get(SAVE_KEY) is Dictionary):
		save_manager.data[SAVE_KEY] = {}
	data = save_manager.data[SAVE_KEY]
	if not data.has("version"):
		data["version"] = 1
	if not data.has("coins"):
		data["coins"] = int(config.get("starting_coins", 0))
	if not (data.get("businesses") is Dictionary):
		data["businesses"] = {}
	if not data.has("last_sim_at"):
		data["last_sim_at"] = now
	for def in businesses():
		var id := str(def["id"])
		if not data["businesses"].has(id):
			data["businesses"][id] = _new_business(def, now)
		else:
			var b: Dictionary = data["businesses"][id]
			if not b.has("unlocked"):
				b["unlocked"] = int(def.get("unlock_cost", 0)) <= 0
			if not b.has("stored"):
				b["stored"] = 0.0
			if not b.has("incident"):
				b["incident"] = false
			if not b.has("next_incident_at"):
				b["next_incident_at"] = 0.0


func _new_business(def: Dictionary, now: float) -> Dictionary:
	var unlocked := int(def.get("unlock_cost", 0)) <= 0
	var next_incident := 0.0
	if unlocked and incident_interval(def) > 0.0:
		next_incident = now + incident_interval(def)
	return {
		"unlocked": unlocked,
		"stored": 0.0,
		"incident": false,
		"next_incident_at": next_incident,
	}


# --- configuration ---------------------------------------------------------

func businesses() -> Array:
	return config.get("businesses", [])


func config_for(id: String) -> Dictionary:
	for def in businesses():
		if str(def.get("id", "")) == id:
			return def
	return {}


func incident_definition(id: String) -> Dictionary:
	var def := config_for(id)
	var inc: Variant = def.get("incident")
	if inc is Dictionary:
		return inc
	return {}


func incident_interval(def: Dictionary) -> float:
	var inc: Variant = def.get("incident")
	if not (inc is Dictionary):
		return 0.0
	return maxf(0.0, float(inc.get("interval_s", 0.0)))


# --- state getters ---------------------------------------------------------

func coins() -> int:
	return int(floor(float(data.get("coins", 0.0)) + EPSILON))


func business_state(id: String) -> Dictionary:
	return (data["businesses"] as Dictionary).get(id, {})


func is_unlocked(id: String) -> bool:
	var b := business_state(id)
	return not b.is_empty() and bool(b.get("unlocked", false))


func stored(id: String) -> int:
	var b := business_state(id)
	return int(floor(float(b.get("stored", 0.0)) + EPSILON))


func stored_float(id: String) -> float:
	var b := business_state(id)
	return float(b.get("stored", 0.0))


func capacity(id: String) -> int:
	return int(config_for(id).get("capacity", 0))


func income_per_min(id: String) -> int:
	return int(config_for(id).get("income_per_min", 0))


func unlock_cost(id: String) -> int:
	return int(config_for(id).get("unlock_cost", 0))


func has_incident(id: String) -> bool:
	var b := business_state(id)
	return not b.is_empty() and bool(b.get("incident", false))


func is_full(id: String) -> bool:
	var cap := float(capacity(id))
	return cap > 0.0 and stored_float(id) >= cap - EPSILON


func needs_collect(id: String) -> bool:
	return stored(id) > 0


func unlocked_count() -> int:
	var count := 0
	for def in businesses():
		if is_unlocked(str(def["id"])):
			count += 1
	return count


# --- simulation ------------------------------------------------------------

## Advances every unlocked business from the previous timestamp to `now`.
## Production stops at the storage cap or at the next incident, whichever
## comes first. Never runs backwards if the clock moved back.
func simulate(now: float = -1.0) -> void:
	var t := _resolve_time(now)
	var last := float(data.get("last_sim_at", t))
	if t <= last:
		return
	for def in businesses():
		var id := str(def["id"])
		var b: Dictionary = (data["businesses"] as Dictionary).get(id, {})
		if b.is_empty() or not bool(b.get("unlocked", false)):
			continue
		_simulate_business(def, b, last, t)
	data["last_sim_at"] = t


func _simulate_business(def: Dictionary, b: Dictionary, from: float, to: float) -> void:
	if bool(b.get("incident", false)):
		return
	var rate := float(def.get("income_per_min", 0)) / 60.0
	var cap := float(def.get("capacity", 0))
	var stored := float(b.get("stored", 0.0))
	if cap <= 0.0 or rate <= 0.0:
		return
	if stored >= cap - EPSILON:
		b["stored"] = cap
		return
	var remaining := to - from
	var dt_cap := (cap - stored) / rate
	var interval := incident_interval(def)
	var dt_incident := INF
	if interval > 0.0:
		var next_inc := float(b.get("next_incident_at", 0.0))
		if next_inc <= 0.0:
			next_inc = from + interval
			b["next_incident_at"] = next_inc
		dt_incident = maxf(0.0, next_inc - from)
	var dt := minf(remaining, minf(dt_cap, dt_incident))
	if dt > 0.0:
		stored = minf(cap, stored + rate * dt)
	if dt_cap <= remaining + EPSILON and dt_cap <= dt_incident:
		b["stored"] = cap
	elif dt_incident <= remaining + EPSILON and dt_incident < dt_cap:
		b["stored"] = stored
		b["incident"] = true
	else:
		b["stored"] = stored


func _schedule_next_incident(def: Dictionary, id: String, now: float) -> void:
	var b := business_state(id)
	var interval := incident_interval(def)
	if interval > 0.0:
		b["next_incident_at"] = now + interval
	else:
		b["next_incident_at"] = 0.0


# --- actions ---------------------------------------------------------------

## Moves stored coins into the shared wallet and resumes production.
func collect(id: String, now: float = -1.0) -> int:
	var t := _resolve_time(now)
	simulate(t)
	var b := business_state(id)
	if b.is_empty() or not bool(b.get("unlocked", false)):
		return 0
	var amount := stored(id)
	if amount <= 0:
		return 0
	b["stored"] = 0.0
	data["coins"] = coins() + amount
	var def := config_for(id)
	var interval := incident_interval(def)
	if interval > 0.0 and not bool(b.get("incident", false)):
		if float(b.get("next_incident_at", 0.0)) <= t:
			b["next_incident_at"] = t + interval
	save()
	return amount


func unlock(id: String, now: float = -1.0) -> bool:
	var t := _resolve_time(now)
	simulate(t)
	var def := config_for(id)
	if def.is_empty():
		return false
	var b := business_state(id)
	if b.is_empty() or bool(b.get("unlocked", false)):
		return false
	var cost := int(def.get("unlock_cost", 0))
	if coins() < cost:
		return false
	data["coins"] = coins() - cost
	b["unlocked"] = true
	b["stored"] = 0.0
	b["incident"] = false
	_schedule_next_incident(def, id, t)
	save()
	return true


## Pays a repair cost from the shared wallet and clears the incident.
func repair(id: String, cost: int, now: float = -1.0) -> bool:
	var t := _resolve_time(now)
	simulate(t)
	if not has_incident(id):
		return false
	var safe_cost := maxi(0, cost)
	if coins() < safe_cost:
		return false
	data["coins"] = coins() - safe_cost
	var b := business_state(id)
	b["incident"] = false
	_schedule_next_incident(config_for(id), id, t)
	save()
	return true


func save() -> void:
	if save_manager != null and save_manager.has_method("save_data"):
		save_manager.save_data()
