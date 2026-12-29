extends RefCounted

static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	if s.done:
		return KEY_ENTER
	match s.stage:
		activity.CLOUD, activity.CALENDAR:
			var wanted: Array = activity.clouds() if s.stage == activity.CLOUD else activity.gaps()
			for mark in s.marks:
				if not wanted.has(mark):
					return KEY_T
			for mark in wanted:
				if not s.marks.has(mark):
					if s.cursor == mark:
						return KEY_SPACE
					return KEY_RIGHT if s.cursor < mark else KEY_LEFT
		activity.WINTER:
			return _turn(s.period, 450)
		activity.WATCH:
			if activity.error_at(0) != 0:
				return _turn(activity.error_at(0), 0) if s.axis == 0 else KEY_TAB
			if activity.error_at(3) != 0:
				return _turn(activity.error_at(3), 0) if s.axis == 1 else KEY_TAB
		activity.SEASON:
			return _turn(s.period, activity.PERIOD)
		activity.DATE:
			return _turn(s.date, activity.undated())
	return KEY_ENTER


static func _turn(value: int, target: int) -> Key:
	if value == target:
		return KEY_ENTER
	return KEY_RIGHT if value < target else KEY_LEFT
