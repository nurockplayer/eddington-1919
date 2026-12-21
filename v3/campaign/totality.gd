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
	ui._text(63, 619, line, 22, ui.GOLD)
	ui._text(63, 664, ("RB" if pad else "H") + "　讓基特看六秒", 26, ui.CREAM)
	ui._text(63, 701, "只有一次，這段時間無法拍攝。", 21, ui.COOL)


static func return_light(ui, run) -> void:
	var remaining: float = run.END - run.clock
	if remaining > 0 and remaining < 6.0:
		var phrase := "快收片！" if run.sim.is_exposing() else "光要回來了。"
		ui._text(1198, 636, "基特　「%s」" % phrase, 24, ui.RED)
		ui._text(1201, 698, "%02d" % ceili(remaining), 41, ui.CREAM, ui.MONO)
		ui._text(1270, 696, "秒後復光", 21, ui.GOLD)
	elif remaining <= 0:
		var line: String = TURN_LABEL.get(run.glimpse, "鳥聲從樹林的另一頭回來。")
		if remaining > -1.7:
			line = "光回來了。"
		ui._center(800, 795, line, 31, ui.CREAM)
