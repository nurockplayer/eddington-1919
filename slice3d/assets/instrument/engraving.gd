@tool
extends RefCounted

# Single-line figures with small terminals, drawn at the drum's physical scale.
const DIGITS := [
	"M2 .3C.9 .3 .6 1.1 .6 2.5S.9 4.7 2 4.7 3.4 3.9 3.4 2.5 3.1 .3 2 .3Z",
	"M.9 1.1L2.2 .3V4.7M1.1 4.7H3.2",
	"M.6 1.1C.9 0 3.4 0 3.3 1.4 3.2 2.4 1 3.3 .6 4.6H3.5",
	"M.7 .8C2.5 -.5 4.3 1.4 2.5 2.1L1.8 2.3C4.4 2.2 3.7 5.8 .6 4.3",
	"M2.9 .4L.5 3.3H3.6M2.9 1.5V4.7M2.1 4.7H3.6",
	"M3.3 .4H1L.8 2.5C4.5 .8 4.1 6 .7 4.4",
	"M3.1 .5C1.1 -.1 .5 2.3 .6 3.4 .7 5.2 3.5 5.1 3.4 3.2 3.3 1.9 1.4 1.7 .7 2.8",
	"M.6 1V.4H3.5L1.4 4.7",
	"M2 2.3C-.1 1.7 .7 .3 2 .3S4.1 1.7 2 2.3 -.1 4.7 2 4.7 4.1 3 2 2.3Z",
	"M.9 4.6C2.9 5.1 3.5 2.8 3.4 1.7 3.3 -.2 .5 0 .6 1.8 .7 3.1 2.6 3.3 3.3 2.2",
]


static func make(vernier: bool, divisions: int) -> ImageTexture:
	var height := 12.0 if vernier else 25.0
	var svg := _sheet(height)
	for step in (11 if vernier else divisions):
		var u := fposmod(0.55 + (0.9 if vernier else 1.0) * step / divisions, 1.0) * 200.0
		var major := step % 5 == 0
		var start := height - 1.5 if vernier else 3.0
		var stop := start - (4.5 if major else 2.8) if vernier else start + (8.0 if major else 4.8)
		var width := (0.78 if major else 0.46) if vernier else (0.92 if major else 0.63)
		if not vernier:
			if step == 0:
				width = 2.23
			elif step == 35:
				width = 1.24
			elif step == 45:
				width = 1.24
			elif step == 44:
				width = 0.73
			elif step == 49:
				width = 1.10
			elif step in [1, 34]:
				width = 0.92
		svg.append('<path d="M%f %fV%f" stroke-width="%f" stroke-linecap="butt"/>' % [u, start, stop, width])
		if major:
			var scale := 0.57 if vernier else 1.51
			var centre := 3.4 if vernier else 17.5
			var height_factor := 1.0
			var numeral_u := u
			var weight := 0.51 if vernier else 0.42
			if not vernier:
				if step == 0:
					# Bring the zero's counter clear of the upper silhouette in the seated view.
					numeral_u -= 3.5
					height_factor = 1.82
					weight = 0.275
				elif step == 40:
					height_factor = 0.72
					weight = 0.48
				elif step == 45:
					height_factor = 0.86
					weight = 0.55
				elif step == 35:
					height_factor = 0.92
					weight = 0.53
			_figure(svg, str(step), numeral_u, centre, scale, weight, height_factor)
	if vernier:
		# The arrow points across the left edge at the whole-turn sleeve.
		svg.append('<path d="M110 .65L108.5 1.9H111.5Z" fill="black" stroke="none"/>')
	return _texture(svg)


static func make_turns(limit: int) -> ImageTexture:
	var svg := _sheet(17.0)
	for turns in range(-limit, limit + 1):
		var u := fposmod(0.55 + float(turns) / (2 * limit + 1), 1.0) * 200.0
		_figure(svg, str(turns), u, 8.5, 1.16, 0.41)
	return _texture(svg)


static func index() -> ImageTexture:
	var svg := _sheet(185.0)
	for step in range(-5, 6):
		var y := 92.5 + step * 10.0
		var length := 46 if step == 0 else (29 if step % 5 == 0 else 19)
		var width := 7.0 if step == 0 else 4.0
		svg.append('<path d="M%d %fH198" stroke-width="%f"/>' % [198 - length, y, width])
	return _texture(svg, 0.25)


static func rule() -> ImageTexture:
	var svg := _sheet(17.0)
	for mm in 106:
		var x := 2.0 + mm * 1.86
		var length := 10 if mm % 10 == 0 else (6 if mm % 5 == 0 else 3)
		svg.append('<path d="M%f 1v%d" stroke-width="0.55"/>' % [x, length])
	return _texture(svg)


static func _sheet(height: float) -> PackedStringArray:
	return PackedStringArray([
		'<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="%d" viewBox="0 0 200 %f" preserveAspectRatio="none">' % [roundi(2048.0 * height / 200.0), height],
		'<rect width="200" height="%f" fill="white"/>' % height,
		'<g fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round">',
	])


static func _figure(svg: PackedStringArray, figure: String, u: float, centre: float, scale: float,
		weight := 0.51, height_factor := 1.0) -> void:
	svg.append('<g transform="translate(%f %f) rotate(90) scale(%f %f) translate(%f -2.5)" stroke-width="%f">' % [u, centre, scale, scale * height_factor, -2.05 * figure.length(), weight])
	for i in figure.length():
		var glyph: String = "M.6 2.5H3.5" if figure[i] == "-" else DIGITS[int(figure[i])]
		svg.append('<path d="%s" transform="translate(%f 0)"/>' % [glyph, 4.1 * i])
	svg.append('</g>')


static func _texture(svg: PackedStringArray, scale := 1.0) -> ImageTexture:
	svg.append('</g></svg>')
	var image := Image.new()
	image.load_svg_from_string("".join(svg), scale)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
