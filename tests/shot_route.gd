extends RefCounted
# Records the Act 1 route through the real game logic at watchable speed:
#   xvfb-run -a godot --path . --rendering-driver opengl3 --windowed --resolution 640x480 --write-movie out.avi --fixed-fps 20 -- --route


func run(m) -> void:
	var st = load("res://tests/selftest.gd").new()
	m.fast = true
	m.say_override = 1.1
	m.walk_mult = 2.2
	await m.get_tree().create_timer(0.5).timeout
	await st._act1(m)
	await m.get_tree().create_timer(1.0).timeout
	print("ROUTE score ", GameState.score, " failures ", st.failures.size())
	m.get_tree().quit()
