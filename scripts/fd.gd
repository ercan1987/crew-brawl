class_name FD
extends RefCounted
## Schnelles Zeichnen für den GL-Compatibility-Renderer (Web).
##
## Godot bündelt Kreise und Polygone dort nicht – jeder Kreis kostet einen eigenen Draw-Call.
## Rechtecke mit derselben Textur werden dagegen zu einem einzigen Draw-Call zusammengefasst,
## auch über Transform-Wechsel hinweg. Deshalb zeichnet FD Kreise, Ellipsen, Linien, Bögen und
## Rechtecke als Ausschnitte einer kleinen Atlas-Textur (Scheibe / Balken / Fläche).
## Die Funktionen spiegeln die draw_*-Methoden von CanvasItem; der erste Parameter ist das CanvasItem.

const R_DISC := Rect2(0, 0, 128, 128)
const R_BAR := Rect2(176, 0, 32, 128)
const R_SOLID := Rect2(304, 48, 32, 32)

static var tex: ImageTexture = null
static var _ci_id := 0
static var _frame := -1
static var _base := Transform2D.IDENTITY


static func _build() -> void:
	var w := 384
	var h := 128
	var data := PackedByteArray()
	data.resize(w * h * 4)
	data.fill(255)
	for y in h:
		for x in w:
			var a := 0.0
			if x < 128:
				var d := Vector2(x + 0.5 - 64.0, y + 0.5 - 64.0).length()
				a = clampf((61.0 - d) / 2.0 + 0.5, 0.0, 1.0)
			elif x >= 136 and x < 248:
				a = clampf(minf(y + 0.5, 127.5 - y) / 3.0, 0.0, 1.0)
			elif x >= 264 and x < 376 and y >= 8 and y < 120:
				a = 1.0
			data[(y * w + x) * 4 + 3] = int(a * 255.0)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	tex = ImageTexture.create_from_image(img)


static func _b(ci: CanvasItem) -> Transform2D:
	if _frame == Engine.get_process_frames() and _ci_id == ci.get_instance_id():
		return _base
	return Transform2D.IDENTITY


## Ersatz für draw_set_transform_matrix
static func xf(ci: CanvasItem, m: Transform2D) -> void:
	_ci_id = ci.get_instance_id()
	_frame = Engine.get_process_frames()
	_base = m
	ci.draw_set_transform_matrix(m)


## Ersatz für draw_set_transform
static func xf3(ci: CanvasItem, pos: Vector2, rot := 0.0, scl := Vector2.ONE) -> void:
	xf(ci, Transform2D(rot, scl, 0.0, pos))


static func circle(ci: CanvasItem, p: Vector2, r: float, col: Color, filled := true, width := -1.0, _aa := false) -> void:
	if not filled:
		arc(ci, p, r, 0.0, TAU, maxi(12, int(r * 0.4)), col, width)
		return
	if tex == null:
		_build()
	ci.draw_texture_rect_region(tex, Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), R_DISC, col)


static func ellipse(ci: CanvasItem, p: Vector2, r: Vector2, col: Color, rot := 0.0) -> void:
	if tex == null:
		_build()
	if rot == 0.0:
		ci.draw_texture_rect_region(tex, Rect2(p - r, r * 2.0), R_DISC, col)
		return
	var b := _b(ci)
	ci.draw_set_transform_matrix(b * Transform2D(rot, p))
	ci.draw_texture_rect_region(tex, Rect2(-r, r * 2.0), R_DISC, col)
	ci.draw_set_transform_matrix(b)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width := -1.0, _aa := false) -> void:
	if tex == null:
		_build()
	var w := maxf(width, 1.0)
	if a.y == b.y:
		ci.draw_texture_rect_region(tex, Rect2(minf(a.x, b.x), a.y - w * 0.5, absf(b.x - a.x), w), R_SOLID, col)
		return
	if a.x == b.x:
		ci.draw_texture_rect_region(tex, Rect2(a.x - w * 0.5, minf(a.y, b.y), w, absf(b.y - a.y)), R_SOLID, col)
		return
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var base := _b(ci)
	ci.draw_set_transform_matrix(base * Transform2D(d.angle(), a))
	ci.draw_texture_rect_region(tex, Rect2(0.0, -w * 0.5, l, w), R_BAR, col)
	ci.draw_set_transform_matrix(base)


## Linie mit runden Enden (Kapsel)
static func capsule(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	line(ci, a, b, col, width)
	circle(ci, a, width * 0.5, col)
	circle(ci, b, width * 0.5, col)


static func rect(ci: CanvasItem, r: Rect2, col: Color, filled := true, width := -1.0, _aa := false) -> void:
	if tex == null:
		_build()
	if filled:
		ci.draw_texture_rect_region(tex, r, R_SOLID, col)
		return
	var w := maxf(width, 1.0)
	var h := w * 0.5
	var p := r.position
	var s := r.size
	ci.draw_texture_rect_region(tex, Rect2(p.x - h, p.y - h, s.x + w, w), R_SOLID, col)
	ci.draw_texture_rect_region(tex, Rect2(p.x - h, p.y + s.y - h, s.x + w, w), R_SOLID, col)
	ci.draw_texture_rect_region(tex, Rect2(p.x - h, p.y + h, w, s.y - w), R_SOLID, col)
	ci.draw_texture_rect_region(tex, Rect2(p.x + s.x - h, p.y + h, w, s.y - w), R_SOLID, col)


static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, width := -1.0, _aa := false) -> void:
	seg = maxi(seg, 2)
	var prev := c + Vector2(cos(a0), sin(a0)) * r
	# leicht überlappen, damit keine Spalten entstehen
	var ext := 1.0 + 0.6 / seg
	for i in range(1, seg + 1):
		var a := a0 + (a1 - a0) * i / seg
		var p := c + Vector2(cos(a), sin(a)) * r
		line(ci, prev, prev + (p - prev) * ext, col, width)
		prev = p


static func polyline(ci: CanvasItem, pts: PackedVector2Array, col: Color, width := -1.0, _aa := false) -> void:
	var n := pts.size()
	if n < 2:
		return
	for i in n - 1:
		line(ci, pts[i], pts[i + 1], col, width)
	if col.a >= 0.99 and width > 2.5:
		for i in range(1, n - 1):
			circle(ci, pts[i], width * 0.5, col)
		if pts[0] == pts[n - 1]:
			circle(ci, pts[0], width * 0.5, col)


## Mehrere gefüllte Polygone (je eine Farbe) in EINEM Draw-Call
static func polys(ci: CanvasItem, shapes: Array) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for s in shapes:
		var poly: PackedVector2Array = s[0]
		var col: Color = s[1]
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			continue
		var o := pts.size()
		pts.append_array(poly)
		for i in poly.size():
			cols.append(col)
		for t in tri:
			idx.append(o + t)
	if idx.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
