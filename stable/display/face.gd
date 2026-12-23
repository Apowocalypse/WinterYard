extends Node2D

var spec: Dictionary
var lines: PackedStringArray
var ink: Color
var footer: bool
var fonts := {}

func setup(style: Dictionary) -> void:
	spec = style
	var system := SystemFont.new()
	system.font_names = PackedStringArray([spec.font.family])
	var base: Font = system if OS.get_system_fonts().has(spec.font.family) else preload("RobotoCondensed.ttf")
	for weight in [500, 700]:
		var f := FontVariation.new()
		f.base_font = base
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		fonts[weight] = f

func width(s: String, size: int, weight: int) -> float:
	return fonts[weight].get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func lettering(s: String, x: float, y: float, size: int, weight: int, opacity := 1.0) -> void:
	var o: Dictionary = spec.outline
	var pos := Vector2(x, y)
	draw_string_outline(fonts[weight], pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, o.px, Color(Color(o.colour), o.alpha))
	draw_string(fonts[weight], pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ink, opacity))

func heading(s: String, style: Dictionary, room: float) -> void:
	var size := int(style.size)
	while size > 1 and width(s, size, style.weight) > room:
		size -= 1
	lettering(s, spec.margin, style.baseline, size, style.weight)
	draw_line(Vector2(spec.margin, style.rule_y), Vector2(spec.margin + room, style.rule_y), Color(ink, spec.rule.alpha), spec.rule.width)

func _draw() -> void:
	if lines.is_empty():
		return
	var canvas := Vector2(spec.canvas_px[0], spec.canvas_px[1])
	var veil := StyleBoxFlat.new()
	veil.bg_color = Color(Color(spec.veil.colour), spec.veil.alpha)
	veil.set_corner_radius_all(spec.veil.radius)
	draw_style_box(veil, Rect2(Vector2.ZERO, canvas))
	var q: Dictionary = spec.corners
	var radius: float = q.radius - q.width * 0.5
	for i in 4:
		var angle := PI + i * PI / 2
		var a := Vector2.from_angle(angle)
		var b := a.rotated(PI / 2)
		var center: Vector2 = canvas / 2 + (a + b) * (canvas / 2 - Vector2.ONE * (q.inset + q.radius))
		draw_arc(center, radius, angle, angle + PI / 2, 24, ink, q.width, true)
		draw_line(center + a * radius, center + a * radius - b * q.length, ink, q.width)
		draw_line(center + b * radius, center + b * radius - a * q.length, ink, q.width)
	var m: float = spec.margin
	var room := canvas.x - 2 * m
	heading(lines[0], spec.title, room)
	if footer:
		heading(lines[-1], spec.big, room)
	var r: Dictionary = spec.rows
	var count := lines.size() - 1 - int(footer)
	var h: float = ((r.bottom_with_big if footer else r.bottom) - r.top) / maxi(count, 1)
	for i in count:
		var parts := lines[i + 1].split(":", true, 1)
		var label := parts[0].strip_edges()
		var value := parts[1].strip_edges() if parts.size() > 1 else ""
		var pulse := value == "-"
		var size := maxi(1, mini(r.size, int(h * 0.76)))
		while size > 1 and width(label, size, r.label_weight) + (60.0 if pulse else width(value, size, r.value_weight) + 26) > room:
			size -= 1
		var y: float = r.top + h * (i + 0.5)
		lettering(label, m, y + size * 0.35, size, r.label_weight, r.label_alpha)
		if pulse:
			var start := Vector2(m + width(label, size, r.label_weight) + 40, y)
			var end := Vector2(m + room, y)
			draw_line(start, end, Color(Color(spec.outline.colour), spec.outline.alpha), 4 + 2 * spec.outline.px)
			draw_line(start, end, ink, 4)
		else:
			lettering(value, m + room - width(value, size, r.value_weight), y + size * 0.35, size, r.value_weight)
