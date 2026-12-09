## Redline Zero balance check (D-867): a bot plays stages headless and reports,
## for each stage, the jets it lost, how long the stage took, how much of the
## enemy force it shot down and how crowded the screen got.
## The bot steers with the sim's autopilot (`auto_dir`), fires all the time and
## drops a bomb when its shield is down to its last level with bullets about.
## Each jet is lost and replaced as in play (99 jets, so a stage always ends).
## Run: <godot> --headless --path . --script scripts/tools/shmup_balance.gd -- [first] [last] [runs] [gun] [difficulty]
##   gun: the power-up level the jet starts each stage with (1 to 5; 4 and 5 add drones and missiles too)
extends SceneTree

const DT := 1.0 / 60.0
const CAP := 300.0   # s: a stage not cleared by then is given up


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 0 else 1
	var last := int(a[1]) if a.size() > 1 else 18
	var runs := int(a[2]) if a.size() > 2 else 3
	var gun := int(a[3]) if a.size() > 3 else 3
	var diff := str(a[4]) if a.size() > 4 else "normal"
	var Sim = load("res://games/shmup/sim.gd")
	print("stage  jets_lost  time_s  killed%%  on_screen(avg/max)  tough%%  bombs   (gun %d, %s, %d runs)" % [gun, diff, runs])
	for st in range(first, last + 1):
		var lost := 0.0
		var secs := 0.0
		var killed := 0.0
		var spawned := 0.0
		var golds := 0.0
		var crowd := 0.0
		var crowd_n := 0.0
		var peak := 0
		var bombs := 0.0
		var unclear := 0
		for run in runs:
			var s = Sim.new()
			s.setup(3, diff, st)
			s._rng.seed = 7919 * st + 104723 * run
			s._elite_rng.seed = 104729 * st + 7907 * run
			s.lives = 99
			for i in gun - 1:
				s.give("P")
			if gun >= 4:
				s.give("K")
			if gun >= 5:
				s.give("H")
			var t := 0.0
			var bomb_wait := 0.0
			var seen := {}
			while t < CAP + Sim.TAKEOFF_TIME:
				var d: int = s.auto_dir()
				var bomb := false
				bomb_wait -= DT
				if s.alive and s.shield_cap <= 1 and s.bombs > 0 and s.bullets.size() >= 6 and bomb_wait <= 0.0:
					bomb = true
					bomb_wait = 3.0
				s.step(DT, d < 0, d > 0, bomb, false, false)
				t += DT
				for en in s.enemies:
					if not seen.has(en.id):
						seen[en.id] = true
						if not en.boss:
							spawned += 1.0
							golds += 1.0 if en.get("elite", false) or str(en.get("skin", "")) != "" else 0.0
				for e in s.events:
					match str(e[0]):
						"enemy_dead":
							if not bool(e[5]):
								killed += 1.0
						"player_dead":
							lost += 1.0
						"bomb_blast":
							bombs += 1.0
				if s.state == Sim.State.PLAY:
					var n := 0
					for en in s.enemies:
						if not en.boss and float(en.pos.y) > -Sim.HALF_H and float(en.pos.y) < Sim.HALF_H:
							n += 1
					crowd += n
					crowd_n += 1.0
					peak = maxi(peak, n)
				if s.state == Sim.State.CLEAR or s.state == Sim.State.OVER:
					break
			if s.state != Sim.State.CLEAR:
				unclear += 1
			secs += t
		print("%5d  %9.1f  %6.0f  %7.0f  %8.1f / %-8d  %5.0f  %5.1f%s" % [st, lost / runs, secs / runs,
			100.0 * killed / maxf(1.0, spawned), crowd / maxf(1.0, crowd_n), peak,
			100.0 * golds / maxf(1.0, spawned), bombs / runs, "" if unclear == 0 else "   (%d not cleared)" % unclear])
	quit()
