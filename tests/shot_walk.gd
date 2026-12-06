extends RefCounted
# Walk demo for the new walk masks and depth layer.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --windowed --resolution 640x480 --write-movie out.avi --fixed-fps 30 -- --walkdemo


func _wait(m, s: float) -> void:
	await m.get_tree().create_timer(s).timeout


func run(m) -> void:
	m.fast = false
	await _wait(m, 0.5)
	GameState.reset()
	for step in [
		["crash_site", "start", [Vector2(560, 290), Vector2(120, 250), Vector2(300, 200)]],
		["junk_field", "start", [Vector2(560, 280), Vector2(100, 290), Vector2(330, 240)]],
		["dark_room", "chute", [Vector2(120, 270), Vector2(500, 250), Vector2(300, 200)]],
		["robot_head", "start", [Vector2(100, 290), Vector2(520, 300), Vector2(250, 230)]],
	]:
		m.change_room(step[0], step[1])
		await _wait(m, 0.4)
		print("ROOM ", step[0], " ", Engine.get_frames_drawn())
		for t in step[2]:
			var path: PackedVector2Array = m.room.find_path(m.player.position, t)
			print("  path to ", t, " via ", path.size(), " points")
			await m.walk_to(t)
		await _wait(m, 0.4)
	m.get_tree().quit()
