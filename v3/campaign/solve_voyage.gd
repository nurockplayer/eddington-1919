extends RefCounted
## Test-only input driver. Navigation searches the currently visible chart.

static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	match activity.mode():
		"fix":
			if s.reverse:
				return KEY_T
			for j in s.knobs.size():
				if s.knobs[j] != 0:
					if j != s.axis:
						return KEY_SPACE
					return KEY_LEFT if s.knobs[j] > 0 else KEY_RIGHT
			return KEY_ENTER
		"pilotage":
			return activity.pilot_key()
		"route":
			var order := preload("annotations.gd").first_leg(activity)
			if order.is_empty():
				return KEY_TAB
			if s.helm != order[0]:
				return KEY_LEFT if s.helm > order[0] else KEY_RIGHT
			if s.power != order[1]:
				return KEY_SPACE
			return KEY_ENTER
		"trim":
			# Cargo ids map to weights [1, 2, 3, 4, 5] then [2, 2, 1, 3, 4, 5, 6].
			var order := [1, 4, 2, 0, 3] if activity.number() == 0 else [2, 5, 6, 0, 3, 1, 4]
			if activity.number() == 1 and activity.list_bias() < 0:
				order = [2, 5, 6, 0, 1, 3, 4]
			if s.picked >= 0:
				var dest := order.find(s.crates[s.picked])
				if dest == s.picked:
					return KEY_TAB
				return KEY_SPACE if s.cursor == dest else (KEY_LEFT if s.cursor > dest else KEY_RIGHT)
			for j in order.size():
				if order[j] != s.crates[j]:
					return KEY_SPACE if j == s.cursor else (KEY_LEFT if s.cursor > j else KEY_RIGHT)
	return KEY_ENTER
