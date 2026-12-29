extends RefCounted
## Eyepiece optics only. Never modify the sky, shutter or photographic model.

const CORONA := preload("res://v3/campaign/corona.png")
const TURN_LABEL := {"seen": "基特畫下了日冕", "cloud": "基特的六秒裡只有雲", "cut": "你提前收回了目鏡"}
const IVORY := Color("fff3d5")


static func optics(ui, run, fov: float, still: bool) -> Vector2:
	var t: float = run.clock
	var radius := 900.0 * 0.262944 / fov
	var centre := Vector2(800.0 + 900.0 * run.sim.drive_error * 0.002 / deg_to_rad(fov), 450.0)
	if t < -6.0 or t >= run.END:
		return centre
	var into := smoothstep(-6.0, -1.0, t)
	var light := 1.0 - smoothstep(0.10, 0.88, run.cover(t))
	# The last gleam appears before the bank crosses the telescope. Return
	# the sky to the measured cloud column before the instruments appear.
	var clearing := 1.0 - smoothstep(1.4, 4.8, t)
	var returning := smoothstep(run.END - 3.5, run.END, t)
	var visibility := maxf(light, maxf(clearing, returning))
	var weight := into * visibility
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("020919", 0.83 * weight))
	var extent := Vector2.ONE * radius * 4.0
	ui.draw_texture_rect(CORONA, Rect2(centre - extent, extent * 2), false, Color(1, 1, 1, weight))
	if t < 1.0 or t > run.END - 3.5:
		var first := t < 1.0
		var dt: float = -t if first else t - run.END + 0.55
		var fire := smoothstep(-0.45, 0.20, dt) * into
		if not first:
			fire *= smoothstep(-3.0, -0.1, dt)
		_beads(ui, centre, radius, -0.76 if first else 2.38, dt, fire, still)
	return centre


static func _beads(ui, c: Vector2, r: float, angle: float, dt: float, fire: float, still: bool) -> void:
	var sweep := 0.025 + 0.53 * smoothstep(0.0, 4.0, dt)
	for i in range(13, 0, -1):
		ui.draw_arc(c, r, angle - sweep, angle + sweep, 48, Color(IVORY, fire * 0.10), i * 1.55, true)
	# Each valley passes the solar edge at a slightly different instant.
	for i in [-5, -3, -2, 1, 2, 4, 5]:
		var spot := c + Vector2.from_angle(angle + 0.081 * i) * r
		var glow := 1.0 if still else smoothstep(-0.38, 0.74, dt - 0.22 * absi(i))
		ui.draw_circle(spot, 1.7 + (absi(i) % 3) * 0.8, Color(IVORY, fire * glow), true, -1, true)
	var pearl := c + Vector2.from_angle(angle) * r
	for i in range(36, 0, -1):
		ui.draw_circle(pearl, i * 3.4, Color(IVORY, fire * 0.14 * exp(-i * 0.087)), true, -1, true)
	var length := 0.58 if still else 1.0
	for a in [0.06, 1.63, -0.72, 0.84]:
		var d := Vector2.from_angle(a) * (182.0 if a == 0.06 else 73.0) * length
		for side in [-1, 1]:
			for i in 20:
				var v: Vector2 = d * side / 20.0
				ui.draw_line(pearl + v * i, pearl + v * (i + 1), Color(IVORY, pow(1 - i * 0.05, 2) * fire), 2, true)
	ui.draw_circle(pearl, 13, Color("fffef6", fire), true, -1, true)


static func exchange(ui, run, beacon: bool, pad: bool, still: bool) -> void:
	var elapsed: float = run.clock - run.handoff
	var remaining: float = run.TURN - elapsed
	var cloud: bool = run.cover(run.clock) >= 0.38
	var caption := "「等一下，雲還在走。」" if cloud else "「下面那一道，好像被風吹走了。」"
	if elapsed < 1.35:
		caption = "三下。和海上那盞燈一樣。" if beacon else "你在片箱上，輕輕敲了三下。"
	# This clock is the only instrument left in view during the handoff.
	var dial := Vector2(139, 135)
	ui.draw_circle(dial, 67, Color("061226", 0.73), true, -1, true)
	ui.draw_arc(dial, 58, 0, TAU, 80, Color(ui.GOLD, 0.35), 1.4, true)
	for i in 6:
		var n := Vector2.from_angle(i * TAU / 6.0 - PI / 2)
		ui.draw_line(dial + n * 49, dial + n * 58, ui.GOLD, 2, true)
	ui.draw_arc(dial, 58, -PI / 2, -PI / 2 + TAU * (ceili(remaining) if still else remaining) / run.TURN, 84, ui.GOLD, 3, true)
	ui._center(139, 150, "%02d" % ceili(remaining), 41, ui.CREAM, ui.MONO)
	ui._text(233, 125, "基特的六秒", 30, ui.CREAM)
	ui._text(233, 168, ("RB" if pad else "H") + "　提前收回", 21, ui.GOLD)
	for i in 3:
		var pos := Vector2(767 + i * 33, 758)
		ui.draw_circle(pos, 4.0, Color(ui.GOLD, 1 if elapsed >= i * 0.31 else 0.2), true, -1, true)
	ui._center(800, 813, caption, 28, ui.CREAM)


static func offer(ui, run, word: int, pad: bool) -> void:
	if not run.can_offer():
		return
	var line: String = ["「我記得，你說六秒。」", "「我站在這裡就好。」"][word] if word in [0, 1] else "基特在目鏡旁等著。"
	if run.cover(run.clock) < 0.38:
		line = "「現在嗎？」他已鬆開了錶鏈。"
	elif run.sim.plates.size() == run.LIMIT:
		line = "「最後一片也收好了。」"
	ui._text(63, 588, line, 22, ui.GOLD)
	ui._text(63, 632, ("RB" if pad else "H") + "　讓基特看六秒", 26, ui.CREAM)
	var warning := "現在他也只看得見雲。只借一次。"
	if run.cover(run.clock) < 0.38:
		warning = "把這段晴空給他，就不能拍照。"
	elif run.cover(run.clock) <= 0.72:
		warning = "薄雲還遮著日冕。六秒只借一次。"
	if run.loaded_at > run.clock and not run.stowed():
		warning = "換片會停。看完還要 %.1f 秒。" % (run.loaded_at - run.clock)
	ui._text(63, 671, warning, 21, ui.COOL)


static func sky_note(run, lookout: bool) -> String:
	var t: float = run.clock
	var density: float = run.cover(t)
	var note := "厚雲，霧光正在累積" if run.sim.is_exposing() else "厚雲，等一等"
	if density < 0.38:
		note = "雲隙已開" if run.sim.is_exposing() or run.loaded_at > t else "雲隙已開，現在能拍"
	elif density <= 0.72:
		note = "薄雲，內圈暗星需要更久" if run.deep else "薄雲，外圈亮星還有機會"
	if lookout:
		var change: float = run.cover(minf(t + 4.0, run.END - 0.01)) - density
		if absf(change) > 0.08:
			note += "　·　" + ("雲在變薄" if change < 0 else "雲正合攏")
	return note


static func instruments(ui, run, game) -> void:
	var t: float = run.clock
	if t < 3.6:
		if t < -3:
			ui._center(800, 795, "全食倒數　%02d" % ceili(-t), 28, ui.GOLD)
		return
	var sim = run.sim
	var left := ceili(run.END - t)
	if not game.overview and not run.stowed():
		_reticle(ui, run, game)
	ui.draw_rect(Rect2(0, 0, 1600, 105), Color(ui.NIGHT, 0.84))
	ui._text(53, 41, "全食剩餘", 20, ui.GOLD)
	ui._text(52, 84, "%02d:%02d" % [left / 60, left % 60], 36, ui.RED if left < 15 else ui.CREAM, ui.MONO)
	if game.speed < 1:
		ui._text(204, 75, "半速", 22, ui.GOLD)
	elif game.speed > 1:
		ui._text(204, 75, "等雲 ×%d" % roundi(game.speed), 22, ui.GOLD)
	offer(ui, run, game.facts.get("kit_word", -1), game.pad)
	if run.stowed():
		ui._center(800, 66, "四片封好。基特卸下了發條。", 27, ui.CREAM)
		ui._text(1280, 64, "封存　4 / 4", 26, ui.GOLD)
		var line := "「等光回來，一人按一只錶。」"
		if run.can_offer():
			line = "還能等雲散，把目鏡讓給基特。"
		ui._footer(line, "Enter　直達復光前八秒　　　Tab　切換營地與目鏡")
		return
	if game.lookout:
		_scout(ui, run)
	if run.last_wind() - t > 0 and run.last_wind() - t <= 5.0:
		ui._center(800, 150, "「營繩在抖，扶好鏡子！」", 24, ui.GOLD)
	elif t >= run.last_wind() and t < run.last_wind() + run.sim.SQUALL_SECONDS:
		if not run.aligned():
			# Show the displacement from the sight's reference, not a
			# prediction of which plates will pass inspection.
			var drift := absi(roundi(sim.drive_error * 10))
			var way := "右" if sim.drive_error < 0 else "左"
			ui._center(800, 150, "「%s！還差 %d 格，別讓星點拉成線！」" % [way, drift], 26, ui.GOLD)
			for i in drift:
				var x := 800 + (i + 1) * (-21 if sim.drive_error < 0 else 21)
				ui.draw_circle(Vector2(x, 105), 3.5, ui.RED)
		elif sim.is_exposing():
			ui._center(800, 150, "「穩住了。我替你數，別鬆手。」", 24, ui.GOLD)
	ui._center(800, 37, "追蹤穩定" if run.aligned() else "指針偏了，往%s調" % ("左 ←" if sim.drive_error > 0 else "右 →"), 22, ui.COOL if run.aligned() else ui.RED)
	ui._scale_bar(800, 83, sim.drive_error)
	ui._text(1285, 41, "內圈　·　暗星" if run.deep else "外圈　·　亮星", 21, ui.GOLD)
	for i in run.LIMIT:
		var box := Rect2(1285 + i * 50, 58, 38, 26)
		ui.draw_rect(box, ui.GOLD if i >= sim.plates.size() else Color("56534e"), false, 1.8)
		if i == sim.plates.size() and sim.is_exposing():
			ui.draw_rect(box.grow(-4), ui.RED)
	var weather := sky_note(run, game.lookout)
	if sim.is_exposing():
		_meter(ui, run, game.goal(), weather)
	else:
		if run.cover(t) > 0.72 and not game.overview and left > 15:
			_plan(ui, run, game.pad)
		var action := "空白鍵　開擋板" if run.loaded_at <= t else "換片中　%.1f 秒" % (run.loaded_at - t)
		ui._footer(weather + "　　　" + action, "建議淨光 %.1f 至 10 秒　　 ← / →  追蹤　　 T　換目標　　 Shift　快轉厚雲　　 Tab　切換視角" % game.goal())


# In the cloud bank the observer can plan a second field. Show what was
# attempted, never how many stars the sealed glass has captured.
static func _plan(ui, run, pad: bool) -> void:
	var inner := 0
	for plate in run.sim.plates:
		inner += int(plate.deep)
	var outer: int = run.sim.plates.size() - inner
	ui.draw_rect(Rect2(1208, 377, 336, 165), Color(ui.NIGHT, 0.80))
	ui._text(1231, 412, "已拍　外圈 %d　內圈 %d" % [outer, inner], 21, ui.CREAM)
	ui._text(1231, 453, "外圈　薄雲裡也能試" if run.deep else "內圈　星暗，偏折更大", 21, ui.GOLD)
	ui._text(1231, 490, "同圈可複測，換圈看差異。" if inner + outer else "晴空短，先拍哪一圈？", 20, ui.COOL)
	ui._text(1231, 524, ("Y" if pad else "T") + ("　改拍外圈亮星" if run.deep else "　改拍內圈暗星"), 20, ui.CREAM)


# The lookout watches an approaching bank. A strip of twelve one-second
# sightings puts the time a handoff will occupy on the same scale.
static func _scout(ui, run) -> void:
	var ink: Color = ui.COOL
	var offerable: bool = run.can_offer()
	ui.draw_rect(Rect2(1208, 146, 336, 195 if offerable else 162), Color(ui.NIGHT, 0.76))
	ui._text(1231, 181, "瞭望　·　前方十二秒", 21, ui.CREAM)
	for i in 12:
		var at := Vector2(1233 + i * 24, 248)
		var cover: float = run.cover(minf(run.END - 0.01, run.clock + i + 0.5))
		var height := 6 + roundi((1.0 - cover) * 43)
		ink = ui.GOLD if cover < 0.38 else (ui.COOL if cover <= 0.72 else Color("5a6a7c"))
		ui.draw_rect(Rect2(at - Vector2(0, height), Vector2(18, height)), ink)
	if offerable:
		ui.draw_polyline(PackedVector2Array([Vector2(1233, 254), Vector2(1233, 261), Vector2(1371, 261), Vector2(1371, 254)]), ui.CREAM, 1.5)
		var clear := 0
		for j in 6:
			if run.cover(run.clock + j + 0.5) < 0.38:
				clear += 1
		ui._text(1233, 286, "借他六秒　約 %d 秒看得清" % clear, 18, ui.CREAM)
	var y := 321 if offerable else 289
	ui._text(1233, y, "金　雲隙", 19, ui.GOLD)
	ui._text(1341, y, "青　薄雲", 19, ui.COOL)
	ui._text(1443, y, "灰　厚雲", 19, ui.CREAM)


static func _reticle(ui, run, game) -> void:
	var c := Vector2(800, 450)
	var scale: float = 900.0 * 0.262944 / game.lens.fov
	var sim = run.sim
	var glow: float = 1.0 - run.cover(run.clock)
	for i in 72:
		var v := Vector2.from_angle(i * TAU / 72)
		ui.draw_line(c + v * 324, c + v * (310 if i % 6 == 0 else 319), Color(ui.GOLD, 0.45), 1, true)
	ui.draw_arc(c, 325, 0, TAU, 180, Color(ui.GOLD, 0.24), 1, true)
	c.x += 900.0 * sim.drive_error * 0.002 / deg_to_rad(game.lens.fov)
	for i in sim.STAR_COUNT:
		var pos: Vector2 = c + sim.star_offsets[i] * scale
		var brightness := smoothstep(0.18 + i * 0.049, 0.55 + i * 0.038, glow)
		ui._spark(pos, 4.3 - i * 0.17, Color(ui.CREAM, brightness))
		# A streak on the ground glass grows in the same direction as
		# the moving field. The developed print keeps the integrated trail.
		if sim.is_exposing() and not run.aligned() and run.clock >= run.last_wind():
			var span: float = clampf(sim._open.signed_drive_trail * 125, -71, 71)
			if absf(span) > 0.5:
				ui.draw_line(pos, pos - Vector2(span, 0), Color(ui.CREAM, brightness * 0.65), 2, true)
		var target: bool = i == (6 if run.deep else 4)
		if target:
			ui.draw_arc(pos, 17, 0, TAU, 40, Color(ui.COOL, 0.52), 1.2, true)
		if (target or i == 0) and game.facts.get("cambridge_tool") == "finder":
			for k in 4:
				var a := k * PI / 2.0
				ui.draw_arc(pos, 25, a - 0.28, a + 0.28, 14, Color(ui.COOL, 0.72), 1.6, true)


static func _meter(ui, run, goal: float, weather: String) -> void:
	# The needles show integrated light and scatter. No plate is developed here.
	var p: Dictionary = run.sim._open
	var fog: float = p.cloudy / run.sim.FOG_FULL_S
	var trail: float = p.duration * run.sim.CENTERED_DRIFT_RATE + p.drive_trail
	var hazard := maxf(fog / 0.60, trail / 0.55)
	var risk := "霧光" if fog / 0.60 >= trail / 0.55 else "拖影"
	var tint: Color = ui.RED if hazard >= 0.67 else ui.COOL
	ui.draw_rect(Rect2(433, 609, 734, 85), Color(ui.NIGHT, 0.90))
	ui._text(461, 643, "淨光　%.1f 秒" % p.clear, 23, ui.CREAM)
	ui._text(870, 643, "霧光 %d%%　拖影 %d%%" % [floori(fog / 0.60 * 100), floori(trail / 0.55 * 100)], 21, tint)
	ui.draw_rect(Rect2(462, 665, 352, 7), Color("504d44"))
	ui.draw_rect(Rect2(462 + goal * 29, 662, (10 - goal) * 29, 13), ui.GOLD)
	var x := 462.0 + minf(p.clear, 12) * 29
	ui.draw_line(Vector2(x, 654), Vector2(x, 682), ui.CREAM, 4)
	ui.draw_rect(Rect2(871, 665, 262, 7), Color("504d44"))
	ui.draw_rect(Rect2(871, 665, 262 * minf(1, hazard), 7), tint)
	ui.draw_line(Vector2(1133, 658), Vector2(1133, 677), ui.RED, 3)
	var cue := "還差 %.1f 秒淨光到金線" % maxf(0.1, goal - p.clear)
	if p.clear >= goal:
		cue = "已到金線，可以收片"
	if hazard >= 0.67:
		cue = risk + "逼近紅線，別再等"
	if hazard >= 1.0:
		cue = risk + "已越線，立即收片"
	if run.clock >= run.END - run.CONTACT_LEAD:
		cue = "復光倒數 %d 秒，快收片！" % ceili(run.END - run.clock)
	ui._footer(cue + "　　　空白鍵　收片", weather + "　　　建議淨光 %.1f 至 10 秒　　　霧光或拖影到 100%% 會掩掉星點" % goal)


# Both watches stop against the same instant of third contact. The drawing
# belongs to the field journal and never changes the photographic simulation.
static func contact_scene(ui, run, game, still: bool) -> void:
	var dt: float = run.clock - run.END
	var scene_time := 0.0 if still else dt
	var c := Vector2(800, 386)
	var r := 168.0 if still else lerpf(118, 194, smoothstep(-7.9, -0.1, dt))
	var daylight := smoothstep(0.0, 2.4, dt)
	var dark := Color("071121")
	ui.draw_rect(Rect2(0, 0, 1600, 900), dark.lerp(Color("425966"), daylight))
	for i in range(32, 0, -1):
		var depth := i / 32.0
		ui.draw_rect(Rect2(0, 715 - depth * 325, 1600, 10.5), Color(Color("49627a").lerp(Color("f1b46f"), daylight), pow(1 - depth, 2) * 0.82))
	var extent := Vector2.ONE * r * 4.0
	ui.draw_texture_rect(CORONA, Rect2(c - extent, extent * 2), false, Color(1, 1, 1, 1.0 - 0.87 * daylight))
	var pearl := c + Vector2.from_angle(2.38) * r
	if dt < 0:
		# A short pearly arc, then the first point of direct light at dt = 0.
		var arc := smoothstep(-2.1, -0.1, dt)
		ui.draw_arc(c, r, 2.24, 2.51, 30, Color(IVORY, arc * 0.56), 3, true)
	else:
		var fire := 1.0 - smoothstep(0.75, 3.6, dt)
		_beads(ui, c, r, 2.38, dt, fire, still)
		if not still:
			for i in range(21, 0, -1):
				ui.draw_circle(pearl, i * (10.0 + 14.0 * daylight), Color(IVORY, 0.062 * fire * exp(-i * 0.06)))
			for angle in [0.04, -0.08, 0.24, -0.34]:
				var ray := Vector2.from_angle(angle)
				var wide := 0.027 * fire
				for side in [-1, 1]:
					var base: Vector2 = ray * side
					ui.draw_colored_polygon(PackedVector2Array([pearl, pearl + base.rotated(wide) * 1200, pearl + base.rotated(-wide) * 1200]), Color(IVORY, 0.069 * fire))
	_horizon(ui, daylight, scene_time)
	if not run.stowed() and dt < 0:
		ui._text(58, 70, "空白鍵　再拍一片" if run.loaded_at <= run.clock else "換片中", 22, ui.COOL)
	if run.can_offer():
		ui._text(58, 109, "H　讓基特看六秒", 22, ui.CREAM)
	if dt >= 0 and not still:
		# Let the field and the live sky behind it reappear together.
		ui.draw_rect(Rect2(0, 0, 1600, 900), Color(IVORY, 0.12 * (1.0 - smoothstep(0.1, 1.4, dt))))
	var marked: bool = run.contact >= 0
	var moment: float = run.contact - run.END if marked else dt
	_watch_face(ui, Vector2(1394, 219), moment, marked)
	if dt >= 0:
		_watch_face(ui, Vector2(206, 219), 0.0, true)
	var line := "「你看左下方。我也按一次。別看我的手。」"
	if marked and dt < 0:
		line = "你的指針停了。基特的還在走。"
	elif dt >= 0:
		line = "「光！」"
		if marked:
			if absf(moment) < 0.05:
				line = "兩只錶停在同一格。"
			else:
				line = "你的錶比基特%s了 %.1f 秒。" % ["早" if moment < 0 else "晚", absf(moment)]
		elif dt > run.CONTACT_TAIL:
			line = "你沒按下去。基特的錶停了，你的還在走。"
	var prompt := "第一點白光亮起時，按 Enter 停錶"
	if marked or dt > run.CONTACT_TAIL:
		prompt = "基特把兩只錶湊到耳邊。「剛才，連海也沒聲音了。」" if dt >= 0 else "海面上還有最後一線夜色。"
	if dt >= 0 and marked and game.facts.get("harbour") == "brothers":
		prompt = "基特用拇指摸著那個繩結。「都到岸了。」"
	ui._center(800, 752, line, 30, ui.CREAM)
	ui._center(800, 811, prompt, 24, ui.GOLD)
	if dt >= 1.0 and (marked or dt > run.CONTACT_TAIL):
		ui._center(800, 864, "稍候自動翻開觀測簿", 19, ui.COOL)


static func _watch_face(ui, centre: Vector2, dt: float, stopped: bool) -> void:
	var brass := Color("e1ad60")
	var ink := Color("192436")
	var rim := Color("996539")
	var bow := centre - Vector2(0, 134)
	ui.draw_arc(bow, 19, -PI, PI, 48, brass, 4, true)
	ui.draw_rect(Rect2(bow + Vector2(-11, 8), Vector2(22, 18)), rim)
	for i in 6:
		ui.draw_line(bow + Vector2(-10 + i * 4, 8), bow + Vector2(-10 + i * 4, 24), brass, 1.3)
	ui.draw_circle(centre, 116, rim, true, -1, true)
	ui.draw_circle(centre, 110, brass, true, -1, true)
	ui.draw_circle(centre, 104, Color("f1e1bd"), true, -1, true)
	ui.draw_arc(centre, 100, 0, TAU, 128, ink, 1, true)
	for i in 60:
		var v := Vector2.from_angle(i * TAU / 60.0 - PI * 0.5)
		ui.draw_line(centre + v * 97, centre + v * (84 if i % 5 == 0 else 91), ink, 2.0 if i % 5 == 0 else 1.0, true)
		if i % 15 == 0:
			var point := centre + v * 67
			ui._center(point.x, point.y + 7, str(60 if i == 0 else i), 20, ink, ui.MONO)
	var hand := Vector2.from_angle((dt + 2.0) * TAU / 60.0 - PI * 0.5)
	ui.draw_line(centre - hand * 19, centre + hand * 89, Color("a23e25"), 3.0, true)
	ui.draw_circle(centre, 6.5, ink, true, -1, true)
	ui.draw_circle(centre, 3, brass)
	var label := "基特" if centre.x < 800 else ("你　·　已按錶" if stopped else "你的懷錶")
	ui._center(centre.x, centre.y + 157, label, 22, ui.CREAM)


static func _horizon(ui, light: float, t: float) -> void:
	var water := Color("16293a").lerp(Color("526874"), light)
	var gold := Color("7292a4").lerp(Color("ffe2aa"), light)
	ui.draw_rect(Rect2(0, 620, 1600, 280), water)
	# Uneven, engraved lines of silver under the advancing shadow.
	for i in 109:
		var x := 810.0 + sin(i * 31.7) * (124 + i * 2.8) + sin(t * 0.76 + i) * 9
		var y := 622.0 + fmod(i * 19.4, 81.0)
		var p := Vector2(x, y)
		ui.draw_line(p, p + Vector2(7 + posmod(i * 17, 56), 0), Color(gold, 0.26 + 0.54 * light), 1.4, true)
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(0, 900)])
		for i in 161:
			var f := i / 160.0
			var edge := pow(absf(2.0 * f - 1.0), 1.8)
			var y := 663.0 + layer * 28 - edge * (217 - layer * 56)
			y += edge * (sin(f * 34 + layer) * 37 + sin(f * 71.0) * 12 + 13 * cos(f * 472 + layer))
			ridge.append(Vector2(10 * i, y))
		ridge.append(Vector2(1600, 900))
		ui.draw_colored_polygon(ridge, [Color("1b3347"), Color("102134"), Color("080f1b")][layer])
	for i in 8:
		var at := Vector2(1192 + i * 37 - t * 8, 497 - sin(i * 0.66) * 48 + 4 * i)
		var wing := Vector2(9.0, -4 + 4 * sin(4 * t + i))
		ui.draw_polyline(PackedVector2Array([at + Vector2(-wing.x, wing.y), at, at + wing]), Color("091425"), 2.1, true)
