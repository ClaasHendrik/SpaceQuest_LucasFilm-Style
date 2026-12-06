extends Node2D
# Roger. 16x30 sprite frames drawn at 2x; origin at his feet.
# Sheet: 0-4 side (stand + 4 walk), 5-9 front, 10-14 back, 15-17 pick-up gesture (side). Left is the side view flipped.

const Art := preload("res://scripts/art.gd")
const FW := 16
const FH := 30
const FEET := 29          # feet baseline inside the frame

var walk_target := Vector2.ZERO
var walking := false
var speed := 130.0
var facing := "side"      # side, front or back
var flip := 1.0
var action := -1          # frame of the pick-up gesture, or -1
var mode := ""            # "", "climb" or "fall"
var talking := false      # mouth flaps while Roger speaks
var fast := false
var spin := 0.0           # tumbling: rotation of the body in radians
var hide_body := false    # death effects replace the body
var fx := ""              # "splat", "brawl" or "shred" while a death effect plays
var fx_t := 0.0
var _fx_tex: Texture2D

var _t := 0.0
var _tex: Texture2D


func _ready() -> void:
	_tex = Art.tex("res://assets/sprites/roger.png")
	_fx_tex = Art.tex("res://assets/sprites/fx.png")


func _process(delta: float) -> void:
	if talking or mode != "" or fx != "":
		_t += delta
		fx_t += delta
		if mode == "tumble":
			spin += delta * 9.0
		queue_redraw()
	if not walking:
		return
	_t += delta
	var to := walk_target - position
	var step := speed * delta
	if to.length() <= step:
		position = walk_target
		walking = false
	else:
		position += to.normalized() * step
		if absf(to.y) > absf(to.x) * 1.3:
			facing = "front" if to.y > 0.0 else "back"
		else:
			facing = "side"
			if absf(to.x) > 1.0:
				flip = 1.0 if to.x > 0.0 else -1.0
	scale.x = flip if facing == "side" else 1.0
	queue_redraw()


# The reach-and-crouch gesture for picking something up (skipped in the fast test mode).
func reach() -> void:
	facing = "side"
	scale.x = flip
	for i in [0, 1, 2, 1]:
		action = i
		queue_redraw()
		await get_tree().create_timer(0.16).timeout
	action = -1
	queue_redraw()


# Climb straight up or down by dy pixels (negative = up) over secs seconds, hands and feet alternating.
func climb(dy: float, secs: float) -> void:
	mode = "climb"
	var y0 := position.y
	var t := 0.0
	var dur := 0.02 if fast else secs
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		position.y = y0 + dy * minf(t / dur, 1.0)
	mode = ""
	queue_redraw()


# Fall by dy pixels, accelerating, arms up and screaming; stays in the pose afterwards.
func fall(dy: float) -> void:
	mode = "fall"
	var y0 := position.y
	var t := 0.0
	var dur := 0.02 if fast else 0.9
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := minf(t / dur, 1.0)
		position.y = y0 + dy * k * k
	queue_redraw()


# Falling head over heels to y (accelerating), spinning, arms and legs flailing.
func tumble(to_y: float) -> void:
	mode = "tumble"
	spin = 0.0
	var y0 := position.y
	var t := 0.0
	var dur := 0.02 if fast else 1.1
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := minf(t / dur, 1.0)
		position.y = y0 + (to_y - y0) * k * k
	mode = ""
	spin = 0.0


# A comic death effect at Roger's feet: "splat", "brawl" (rat) or "shred" (shredder).
func play_fx(kind: String, secs: float) -> void:
	fx = kind
	fx_t = 0.0
	hide_body = true
	var t := 0.0
	var dur := 0.05 if fast else secs
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
	fx = ""
	queue_redraw()


func _draw_fx() -> void:
	if _fx_tex == null:
		return
	var sc := 2.0
	if fx == "splat":
		var r := Rect2(0, 0, 64, 44)
		var pop := minf(fx_t / 0.12, 1.0)
		var sz := r.size * sc * (0.5 + 0.5 * pop)
		draw_texture_rect_region(_fx_tex, Rect2(-sz.x / 2.0, -sz.y + 6.0, sz.x, sz.y), r)
	elif fx == "brawl" or fx == "shred":
		var puffs := [Rect2(0, 58, 40, 32), Rect2(40, 58, 40, 32), Rect2(80, 58, 40, 32)]
		for i in 3:
			var a := fx_t * 7.0 + i * 2.1
			var c := Vector2(cos(a) * 16.0, -30.0 + sin(a * 1.3) * 12.0 - i * 6.0)
			draw_texture_rect_region(_fx_tex, Rect2(c.x - 40.0, c.y - 32.0, 80, 64), puffs[(i + int(fx_t * 6.0)) % 3])
		var wi := (int(fx_t * 3.0) % 2) if fx == "brawl" else 2
		var words := [Rect2(0, 44, 40, 14), Rect2(40, 44, 40, 14), Rect2(80, 44, 40, 14)]
		draw_texture_rect_region(_fx_tex, Rect2(-40.0 + (fmod(fx_t * 40.0, 30.0) if fx == "brawl" else 0.0), -92.0 - sin(fx_t * 9.0) * 4.0, 80, 28), words[wi])
		for i in 3:
			var a2 := fx_t * 9.0 + i * 2.1
			draw_texture_rect_region(_fx_tex, Rect2(cos(a2) * 34.0 - 8.0, -52.0 + sin(a2) * 20.0, 16, 16), Rect2(48 + i * 8, 90, 8, 8))
		if fx == "shred":      # the boots shoot out of the far side
			var bx := minf(fx_t * 140.0, 110.0)
			draw_texture_rect_region(_fx_tex, Rect2(30.0 + bx, -16.0 - sin(minf(fx_t, 0.9) * 3.5) * 40.0, 28, 16), Rect2(32, 90, 14, 8))


func face(dir: String) -> void:
	facing = dir
	scale.x = flip if dir == "side" else 1.0
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	if fx != "":
		_draw_fx()
	if hide_body:
		return
	var base := 0
	if facing == "front":
		base = 5
	elif facing == "back":
		base = 10
	var frame := 0
	if walking:
		frame = 1 + int(_t * 7.0) % 4
	var idx := base + frame
	if action >= 0:
		idx = 15 + action
	elif mode == "climb":
		idx = 18 + int(_t * 6.0) % 4
	elif mode == "fall":
		idx = 22 + int(_t * 8.0) % 2
	elif talking and not walking and int(_t * 7.0) % 2 == 0:
		idx = 25 if facing == "front" else (24 if facing == "side" else idx)
	if mode == "tumble":
		draw_set_transform(Vector2(0, -FH), spin, Vector2.ONE)
		draw_texture_rect_region(_tex, Rect2(-FW, -FH, FW * 2, FH * 2), Rect2((22 + int(_t * 10.0) % 2) * FW, 0, FW, FH))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_texture_rect_region(_tex, Rect2(-FW, -FEET * 2, FW * 2, FH * 2), Rect2(idx * FW, 0, FW, FH))
