extends RefCounted
# Records the death animations (without the death screen):
#   xvfb-run -a godot --path . --rendering-driver opengl3 --windowed --resolution 640x480 --write-movie out.avi --fixed-fps 30 -- --deaths


func _wait(m, s: float) -> void:
	await m.get_tree().create_timer(s).timeout


func run(m) -> void:
	m.fast = false
	await _wait(m, 0.4)
	GameState.reset()
	print("DEATH fall ", Engine.get_frames_drawn())
	m.change_room("rail_west", "jump")
	await _wait(m, 0.8)
	m.room._fall_death(m)
	await _wait(m, 3.4)
	print("DEATH shredder ", Engine.get_frames_drawn())
	m.change_room("conveyor", "start")
	await _wait(m, 0.5)
	m.player.position = Vector2(150, 262)
	m.room.shred = 1.0
	await m.walk_to(Vector2(356.0, 262.0))
	await m.player.play_fx("shred", 1.9)
	await _wait(m, 0.8)
	print("DEATH rats ", Engine.get_frames_drawn())
	m.change_room("dark_room", "chute")
	await _wait(m, 0.8)
	await m.room._rat_run(m, m.player.position.y, 640.0, m.player.position.x + 26.0, 1.2)
	await m.player.play_fx("brawl", 2.2)
	m.room.rat_on = true
	m.room.rat_pos = m.player.position
	m.room.rat_dir = -1.0
	await _wait(m, 1.6)
	print("DEATH end ", Engine.get_frames_drawn())
	m.get_tree().quit()
