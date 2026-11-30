extends RefCounted
## Deterministic stand-in player for tests and captures: rehearses, trims the
## drive, opens the shutter through each scheduled cloud thinning, changes the
## holder, holds Look Up twice (once with the shutter closed, once with it open
## as the middle thinning closes, so the plate keeps taking cloud and the
## receipt shows what looking up cost),
## and picks a Kit's-page line.

const Sundy := preload("res://scripts/v3/sundy_totality.gd")

var kit_choice := 0
var look_at_t := 75.0          # game seconds; a quiet stretch on every seed
var look_real_s := 3.0
var _look_left := -1.0
var _looked := false
var open_look_gap := 1         # look up 1 s before this gap closes, shutter open
var open_look_real_s := 5.0    # long enough for the closing cloud to fog that plate
var _looked_open := false
var _gap := 0
var events: Array = []


func tick(ctl, dt: float) -> void:
	match ctl.beat:
		Sundy.Beat.REHEARSAL:
			if not ctl.practiced:
				ctl.press_shutter()
			elif ctl.practice_open_left <= 0.0 and not ctl.holder_loaded:
				ctl.press_holder()
		Sundy.Beat.PARTIAL:
			_trim(ctl, dt)
		Sundy.Beat.WORK:
			_work(ctl, dt)
		Sundy.Beat.CONTACT:
			if ctl.sim.is_exposing():
				ctl.press_shutter()
		Sundy.Beat.RECEIPT:
			if ctl.kit_page_line < 0 and ctl._choice_box.visible:
				ctl.choose_kit_page(kit_choice)


func _trim(ctl, dt: float) -> void:
	var err: float = ctl.sim.drive_error
	if absf(err) > 0.015:
		ctl.trim(-signf(err), minf(dt, absf(err) / 0.62))


func _work(ctl, dt: float) -> void:
	if _look_left > 0.0:
		_look_left -= dt
		if _look_left <= 0.0:
			ctl.set_look_hold(false)
			events.append(["look_end", ctl.t_game])
		return
	_trim(ctl, dt)
	var t: float = ctl.t_game
	if not _looked and t >= look_at_t and not ctl.sim.is_exposing():
		_looked = true
		_look_left = look_real_s
		ctl.set_look_hold(true)
		events.append(["look_start", t])
		return
	if not _looked_open and ctl.sim.is_exposing() and _gap == open_look_gap \
			and t >= float(ctl.sim.gaps[_gap].t) + float(ctl.sim.gaps[_gap].d) - 1.0:
		_looked_open = true
		_look_left = open_look_real_s
		ctl.set_look_hold(true)
		events.append(["look_start_open", t])
		return
	if ctl.can_change_holder():
		ctl.press_holder()
		return
	if _gap >= ctl.sim.gaps.size():
		return
	var g: Dictionary = ctl.sim.gaps[_gap]
	var open_at := float(g.t) - 0.5
	var close_at := float(g.t) + float(g.d) + 0.5
	if ctl.sim.is_exposing():
		if t >= close_at and ctl.can_toggle_shutter():
			ctl.press_shutter()
			events.append(["close", t])
			_gap += 1
	elif t >= close_at:
		_gap += 1
	elif t >= open_at and ctl.can_toggle_shutter():
		ctl.press_shutter()
		events.append(["open", t])
