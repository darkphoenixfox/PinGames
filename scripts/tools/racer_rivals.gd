## Turbo Run rivals (D-921): a stand-in player drives at a steady share of the
## clock's pace (1.0 = just makes the finish) with a few crashes, and this prints
## the place it holds at each checkpoint and where each rival is passed.
## Run: <godot> --headless --path . --script scripts/tools/racer_rivals.gd [-- --car=N]
extends SceneTree

const Sim = preload("res://games/racer/sim.gd")
const DT := 1.0 / 60.0


func _init() -> void:
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			only = int(a.get_slice("=", 1))
	for car in Sim.CARS.size():
		if only >= 0 and car != only:
			continue
		for k in [0.8, 0.9, 1.0, 1.03, 1.06]:
			for sd in [1, 2]:
				_run(car, k, sd)
	quit()


func _run(car: int, k: float, sd: int) -> void:
	var sim = Sim.new()
	sim.setup(sd)
	sim.car = car
	sim.freeze_time = true
	sim.setup_rivals(sd)
	sim.state = Sim.State.RACE
	var length: float = Sim.FINISH_STAGE * Sim.CHECKPOINT_EVERY
	var pace: float = length / sim.rivals.race_time() * k
	var places := []
	var passes := {}
	var lost := 0
	var bumps := 0
	var spins := 0
	var t := 0.0
	while sim.s < length and t < 700.0:
		# Traffic lives round the player; here only the rivals and the player's place matter.
		sim.events.clear()
		sim.v = minf(pace, t * 13.0)
		sim.s += sim.v * DT
		sim.x = move_toward(sim.x, sim.x + sim._autopilot() * 6.0, 8.0 * DT)
		sim.track.ensure(sim.s + 1500.0)
		sim.rivals.update(DT)
		for e in sim.events:
			match e[0]:
				"rival_pass":
					if int(e[2]) > 0:
						passes[int(e[1])] = snappedf(sim.s / Sim.CHECKPOINT_EVERY, 0.1)
				"rival_lost": lost += 1
				"rival_bump": bumps += 1
				"rival_spin": spins += 1
		if sim.s >= (places.size() + 1) * Sim.CHECKPOINT_EVERY:
			places.append(sim.rivals.position())
		t += DT
	print("car %d pace %.2f seed %d: place by stage %s  passed at %s  lost %d bumps %d spins %d" % [car, k, sd, places, passes, lost, bumps, spins])
