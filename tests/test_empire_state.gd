extends SceneTree
## Headless tests for the idle empire state: offline simulation, storage cap,
## incidents, shared wallet, unlocks and repairs.

const Empire := preload("res://core/empire_state.gd")


class FakeSave:
	extends Node
	var data: Dictionary = {"version": 3, "games": {}, "settings": {"difficulty": 0}}
	var saves := 0

	func save_data() -> void:
		saves += 1


var _failures := 0
var _checks := 0


func _initialize() -> void:
	print("== empire: farm production and incident ==")
	var save := FakeSave.new()
	var st: Empire = Empire.new(save, 1000.0)
	check(st.coins() == 80, "starting coins")
	check(st.is_unlocked("farm"), "farm starts unlocked")
	check(not st.is_unlocked("pizzeria"), "pizzeria starts locked")
	check(st.businesses().size() == 10, "ten businesses configured")

	st.simulate(1010.0)
	check(st.stored("farm") == 10, "farm produces 60/min = 10 in 10s")
	check(st.coins() == 80, "stored coins not in wallet yet")

	var got := st.collect("farm", 1010.0)
	check(got == 10, "collect returns stored coins")
	check(st.coins() == 90, "collect adds to shared wallet")
	check(st.stored("farm") == 0, "collect empties business storage")

	# Next incident is at t=1240 (started at 1000). Simulation stops there.
	st.simulate(1260.0)
	check(st.has_incident("farm"), "farm incident triggers at interval")
	check(st.stored("farm") == 230, "production stops at incident time")
	st.simulate(2000.0)
	check(st.stored("farm") == 230, "incident stops further production offline")

	var coins_before := st.coins()
	check(st.repair("farm", 35, 2000.0), "repair pays and clears incident")
	check(st.coins() == coins_before - 35, "repair deducts shared coins")
	check(not st.has_incident("farm"), "incident cleared after repair")
	st.simulate(2010.0)
	check(st.stored("farm") == 240, "production resumes after repair")
	check(not st.repair("farm", 35, 2010.0), "repair rejected without incident")

	# Clock moving backwards never rewinds production.
	st.simulate(900.0)
	check(st.stored("farm") == 240, "backwards clock does not rewind stored coins")

	print("== empire: unlock, cap and collection ==")
	var save2 := FakeSave.new()
	var st2: Empire = Empire.new(save2, 0.0)
	check(not st2.unlock("pizzeria", 0.0), "cannot unlock without enough coins")
	st2.simulate(240.0)
	check(st2.has_incident("farm"), "farm incident occurs before cap")
	var farm_got := st2.collect("farm", 240.0)
	check(farm_got == 240, "farm collected amount")
	check(st2.coins() == 320, "wallet after first farm collection")
	check(st2.unlock("pizzeria", 240.0), "pizzeria unlocked with shared coins")
	check(st2.coins() == 200, "unlock cost deducted")
	check(st2.is_unlocked("pizzeria") and st2.unlocked_count() == 2, "unlocked business count")
	check(not st2.unlock("pizzeria", 240.0), "cannot unlock twice")
	check(st2.stored("pizzeria") == 0, "new business starts empty")

	st2.simulate(600.0)
	check(st2.stored("pizzeria") == 600 and st2.is_full("pizzeria"), "pizzeria reaches storage cap")
	st2.simulate(1000.0)
	check(st2.stored("pizzeria") == 600, "full business stops producing offline")
	var pizza_got := st2.collect("pizzeria", 1000.0)
	check(pizza_got == 600, "collect full business amount")
	check(st2.coins() == 800, "wallet after cap collection")
	check(st2.stored("pizzeria") == 0, "storage emptied after collect")
	st2.simulate(1060.0)
	check(st2.stored("pizzeria") == 100, "production resumes after collecting")

	print("== empire: value formatting and config ==")
	check(st2.income_per_min("farm") == 60, "farm rate from config")
	check(st2.income_per_min("pizzeria") == 100, "pizzeria rate from config")
	check(st2.capacity("pizzeria") == 600, "pizzeria capacity from config")
	check(st2.incident_definition("farm").get("pad", "") == "FARMHAND", "farm incident pad configured")
	check(st2.incident_definition("pizzeria").is_empty(), "pizzeria has no incident yet")

	print("\n%d checks, %d failures" % [_checks, _failures])
	save.free()
	save2.free()
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
