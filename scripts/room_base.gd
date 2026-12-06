extends Node2D
# Base class for rooms. Art is 320x132 native, shown 2x (640x264). Coordinates in code are stage pixels;
# use R() and P() to write them in art pixels.
# Hotspot dictionary: id, name, rect (Rect2), approach (Vector2, optional), default_verb (optional),
# visible (Callable -> bool, optional), verbs {verb_name: Callable(main, other_dict)}.

const Art := preload("res://scripts/art.gd")

var id := ""
var title := ""
var bg := ""
var no_player := false
var walk_poly := PackedVector2Array()
var hotspots: Array = []
var entries: Dictionary = {}
var walk_img: Image = null          # <bg>_walk.png (from the original control layer): white = walkable
var pri_tex: Texture2D = null       # <bg>_pri.png (from the original priority layer): grey = priority * 16
var pri_img: Image = null
var _astar: AStarGrid2D = null
const CELL := 4                     # path grid cell in stage pixels (2 art pixels)


static func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * 2, y * 2, w * 2, h * 2)


static func P(x: float, y: float) -> Vector2:
	return Vector2(x * 2, y * 2)


static func PP(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p[0] * 2, p[1] * 2))
	return out


func current_bg() -> String:
	return bg


func _draw() -> void:
	var t := Art.tex("res://assets/backgrounds/%s.png" % current_bg())
	if t != null:
		var off := 0.0                                         # older 144-row rooms sit at the top of the 160-row picture area
		draw_rect(Rect2(0, 0, 640, 320), Color.BLACK)
		draw_texture_rect(t, Rect2(0, off, 640, t.get_height() * 2), false)
	else:
		draw_rect(Rect2(0, 0, 640, 320), Color.DARK_SLATE_GRAY)
	if OS.has_environment("HOTSPOTS"):   # debug overlay: hotspot rectangles and the walkable area
		for h in hotspots:
			draw_rect(h["rect"], Color(1, 1, 0, 0.9), false, 1.0)
			if h.has("approach"):
				draw_circle(h["approach"], 3, Color(1, 0, 0))
		draw_polyline(walk_poly + PackedVector2Array([walk_poly[0]]) if walk_poly.size() > 0 else walk_poly, Color(0, 1, 1, 0.8), 1.0)


func on_enter(_main) -> void:
	pass


func add_hotspot(h: Dictionary) -> void:
	hotspots.append(h)


func get_hotspot(hid: String) -> Dictionary:
	for h in hotspots:
		if h["id"] == hid:
			return h
	return {}


func _is_visible(h: Dictionary) -> bool:
	var v = h.get("visible")
	return not (v is Callable) or v.call()


func hotspot_at(p: Vector2) -> Dictionary:
	for i in range(hotspots.size() - 1, -1, -1):
		var h: Dictionary = hotspots[i]
		if _is_visible(h) and (h["rect"] as Rect2).has_point(p):
			return h
	return {}


func clamp_to_walk(p: Vector2) -> Vector2:
	if walk_img != null:
		return _nearest_walkable(p)
	if walk_poly.size() < 3 or Geometry2D.is_point_in_polygon(p, walk_poly):
		return p
	var best := p
	var best_d := INF
	for i in walk_poly.size():
		var q := Geometry2D.get_closest_point_to_segment(p, walk_poly[i], walk_poly[(i + 1) % walk_poly.size()])
		var d := p.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


# ---------------------------------------------------------------- walk mask, paths and depth (original control / priority layers)
func load_maps() -> void:
	walk_img = _load_image("res://assets/backgrounds/%s_walk.png" % bg)
	pri_tex = Art.tex("res://assets/backgrounds/%s_pri.png" % bg) if FileAccess.file_exists("res://assets/backgrounds/%s_pri.png" % bg) else null
	pri_img = _load_image("res://assets/backgrounds/%s_pri.png" % bg)
	if walk_img == null:
		return
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, 640 / CELL, 320 / CELL)
	_astar.cell_size = Vector2(1, 1)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for cy in 320 / CELL:
		for cx in 640 / CELL:
			if not walkable(Vector2(cx * CELL + CELL / 2, cy * CELL + CELL / 2)):
				_astar.set_point_solid(Vector2i(cx, cy), true)


func _load_image(path: String) -> Image:
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		return null
	if ResourceLoader.exists(path):
		var t = load(path)
		return (t as Texture2D).get_image() if t != null else null
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return img if img != null and not img.is_empty() else null


func walkable(p: Vector2) -> bool:
	if walk_img == null:
		return true
	var x := clampi(int(p.x / 2.0), 0, 319)
	var y := clampi(int(p.y / 2.0), 0, 159)
	return walk_img.get_pixel(x, y).r > 0.5


func _nearest_walkable(p: Vector2) -> Vector2:
	if walkable(p):
		return p
	var best := p
	var best_d := INF
	for cy in 320 / CELL:
		for cx in 640 / CELL:
			if not _astar.is_point_solid(Vector2i(cx, cy)):
				var q := Vector2(cx * CELL + CELL / 2, cy * CELL + CELL / 2)
				var d := p.distance_squared_to(q)
				if d < best_d:
					best_d = d
					best = q
	return best


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 3.0) + 1
	for i in n + 1:
		if not walkable(a.lerp(b, float(i) / n)):
			return false
	return true


# Waypoints from a to b that stay on walkable ground; the last one is b (snapped to the floor if it was not walkable).
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var target := clamp_to_walk(b)
	if _astar == null:
		return PackedVector2Array([target])
	var ca := Vector2i(clampi(int(a.x) / CELL, 0, 639 / CELL), clampi(int(a.y) / CELL, 0, 319 / CELL))
	var cb := Vector2i(clampi(int(target.x) / CELL, 0, 639 / CELL), clampi(int(target.y) / CELL, 0, 319 / CELL))
	if _astar.is_point_solid(ca):
		var q := _nearest_walkable(a)
		ca = Vector2i(int(q.x) / CELL, int(q.y) / CELL)
	if _astar.is_point_solid(cb):
		return PackedVector2Array([target])
	var ids := _astar.get_id_path(ca, cb)
	if ids.size() < 2:
		return PackedVector2Array([target])
	var pts: Array = [a]
	for i in range(1, ids.size() - 1):
		pts.append(Vector2(ids[i].x * CELL + CELL / 2, ids[i].y * CELL + CELL / 2))
	pts.append(target)
	var out := PackedVector2Array()
	var i := 0
	while i < pts.size() - 1:        # string pulling: skip to the furthest waypoint that can be reached in a straight line
		var j := pts.size() - 1
		while j > i + 1 and not _clear_line(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


# The depth layer: a copy of the picture drawn over Roger wherever the original priority is higher than his.
func make_fg() -> Sprite2D:
	var t := Art.tex("res://assets/backgrounds/%s.png" % current_bg())
	if t == null or pri_tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = t
	sp.centered = false
	sp.scale = Vector2(2, 2)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D pri_tex : filter_nearest;
uniform float roger_pri = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float p = floor(texture(pri_tex, UV).r * 255.0 / 16.0 + 0.5);
	float show = (p > roger_pri + 0.5 && p > 0.5 && p < 14.5) ? 1.0 : 0.0;
	COLOR = vec4(c.rgb, c.a * show);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pri_tex", pri_tex)
	sp.material = mat
	return sp


static func priority_for(y: float) -> float:
	var y190 := y / 2.0 * 190.0 / 160.0
	return float(clampi(int((y190 - 42.0) * 14.0 / 148.0) + 1, 1, 14))


# Share of Roger's sprite that would be hidden behind scenery if his feet were at this stage position.
func hidden_fraction(feet: Vector2) -> float:
	if pri_img == null:
		return 0.0
	var band := priority_for(feet.y)
	var cx := int(feet.x / 2.0)
	var cy := int(feet.y / 2.0)
	var n := 0
	var hid := 0
	for y in range(cy - 15, cy + 1):
		for x in range(cx - 4, cx + 4):
			if x < 0 or y < 0 or x > 319 or y > 159:
				continue
			n += 1
			var pr := int(round(pri_img.get_pixel(x, y).r * 255.0 / 16.0))
			if pr > band and pr > 0 and pr < 15:
				hid += 1
	return float(hid) / maxf(n, 1.0)


# A place to stand close to p (stage px) where Roger is on the floor and not swallowed by scenery: used for entry and approach points.
func visible_spot(p: Vector2) -> Vector2:
	if walk_img == null:
		return p
	var q := clamp_to_walk(p)
	if hidden_fraction(q) <= 0.2:
		return q
	var r := 4.0
	while r < 200.0:
		var steps := int(TAU * r / 4.0) + 1
		for i in steps:
			var a := TAU * i / steps
			var c := q + Vector2(cos(a), sin(a) * 0.6) * r
			if c.x >= 0 and c.x < 640 and c.y >= 0 and c.y < 320 and walkable(c) and hidden_fraction(c) <= 0.15:
				return c
		r += 4.0
	return q
