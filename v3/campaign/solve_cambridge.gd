extends RefCounted
## Input driver for the campaign test harness. It never edits the activity.

static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	if s.done:
		return KEY_ENTER
	match s.stage:
		activity.ORIENT:
			if s.flipped:
				return KEY_SPACE
			if s.glass != activity.glass_index():
				return KEY_TAB
			if s.turn != 0:
				return KEY_LEFT if s.turn <= 12 else KEY_RIGHT
		activity.WALK:
			var pattern: Array = activity.trail()
			if s.turn != 0:
				return KEY_TAB
			for i in s.picks.size():
				if s.picks[i] != pattern[i]:
					return KEY_T
			if s.picks.size() < pattern.size():
				return _pick(s.cursor, pattern[s.picks.size()])
		activity.REPAIR:
			if not s.inspecting:
				for i in activity.knobs():
					if s.screws[i] != 0:
						if s.axis != i:
							return KEY_TAB
						return KEY_LEFT if s.screws[i] > 0 else KEY_RIGHT
			else:
				var bad: Array = activity.faults()
				for n in s.picks:
					if not bad.has(n):
						return KEY_T
				for n in bad:
					if not s.picks.has(n):
						return _pick(s.cursor, n)
		activity.FIT:
			var model: Array = activity.training()
			if s.bend != model[0]:
				if s.axis != 0:
					return KEY_TAB
				return KEY_RIGHT if s.bend < model[0] else KEY_LEFT
			if s.stretch != model[1]:
				if s.axis != 1:
					return KEY_TAB
				return KEY_RIGHT if s.stretch < model[1] else KEY_LEFT
		activity.ANCHORS:
			for n in s.picks:
				if not n in [9, 11]:
					return KEY_T
			for n in [9, 11]:
				if not s.picks.has(n):
					return _pick(s.cursor, n)
	return KEY_ENTER


static func _pick(cursor: int, target: int) -> Key:
	if cursor == target:
		return KEY_SPACE
	return KEY_RIGHT if posmod(target - cursor, 13) <= 6 else KEY_LEFT
