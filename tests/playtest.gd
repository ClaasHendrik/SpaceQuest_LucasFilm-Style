extends RefCounted
# Act 1 smoke test: godot --headless --path . -- --playtest
# Every Act 1 room: enter by every entry, walk to every hotspot's approach point, look at it, and walk to random floor points.
# Reports anything stuck, unreachable, hidden behind scenery, or slow.

const ROOMS := ["crash_site", "tube_entrance", "wire_tube", "robot_head", "yard", "junk_field", "junk_tower", "conveyor",
	"rail_west", "rail_window", "rail_tower", "dark_room", "cockpit"]
var problems: Array = []
var checks := 0


func note(room: String, what: String) -> void:
	problems.append("%s: %s" % [room, what])
	print("  PROBLEM ", room, ": ", what)


func run(m) -> void:
	m.fast = true
	await m.get_tree().create_timer(0.3).timeout
	GameState.reset()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for rid in ROOMS:
		GameState.reset()
		m.change_room(rid, "start")
		await m.get_tree().process_frame
		var r = m.room
		print("--- ", rid, "  (", r.hotspots.size(), " hotspots, mask ", r.walk_img != null, ")")
		for ek in r.entries:
			m.change_room(rid, ek)
			await m.get_tree().process_frame
			checks += 1
			var hf: float = m.room.hidden_fraction(m.player.position)
			if hf > 0.2:
				note(rid, "entry '%s' leaves Roger %d%% hidden" % [ek, hf * 100])
			if m.room.walk_img != null and not m.room.walkable(m.player.position):
				note(rid, "entry '%s' is not on walkable ground" % ek)
		m.change_room(rid, "start")
		await m.get_tree().process_frame
		for h in m.room.hotspots:
			if not m.room._is_visible(h):
				continue
			checks += 1
			var t0 := Time.get_ticks_msec()
			await m.act("Look at", "hotspot", h["id"])
			var dt := Time.get_ticks_msec() - t0
			if dt > 4000:
				note(rid, "'%s' took %d ms to look at" % [h["id"], dt])
			if h.has("approach"):
				var want: Vector2 = m.room.visible_spot(h["approach"])
				if m.player.position.distance_to(want) > 10.0 and m.room.walk_img != null:
					note(rid, "hotspot '%s': Roger stopped %d px short of the approach point" % [h["id"], m.player.position.distance_to(want)])
				var hf2: float = m.room.hidden_fraction(m.player.position)
				if OS.has_environment("VERBOSE"):
					print("    ", h["id"], " approach ", h["approach"], " -> stood at ", m.player.position.round(), " hidden ", int(hf2 * 100), "%")
				if hf2 > 0.2:
					note(rid, "hotspot '%s': Roger %d%% hidden at the approach point" % [h["id"], hf2 * 100])
		# random walks on the floor
		if m.room.walk_img != null:
			for i in 12:
				var p := Vector2(rng.randf_range(10, 630), rng.randf_range(60, 310))
				if not m.room.walkable(p):
					continue
				checks += 1
				var t1 := Time.get_ticks_msec()
				await m.walk_to(p)
				if m.player.position.distance_to(p) > 8.0:
					note(rid, "walk to %s ended at %s (stuck?)" % [p, m.player.position.round()])
				if Time.get_ticks_msec() - t1 > 8000:
					note(rid, "walk to %s took very long" % p)
	print("=== %d checks, %d problems" % [checks, problems.size()])
	for p in problems:
		print("  ", p)
	print("PLAYTEST ", "PASS" if problems.is_empty() else "ISSUES")
	m.get_tree().quit()
