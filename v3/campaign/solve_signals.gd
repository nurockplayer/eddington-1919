extends RefCounted

static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	match s.stage:
		"splice":
			for i in range(1, s.offset.size()):
				if s.offset[i] == 0 and not s.reversed[i]:
					continue
				if i != s.strip:
					return KEY_SPACE
				if s.reversed[i]:
					return KEY_T
				return KEY_LEFT if s.offset[i] > 0 else KEY_RIGHT
		"read":
			var field: int = s.field
			var digits: String = activity.slip()
			if s.transcript[field] != int(digits[field]):
				var turn := posmod(int(digits[field]) - s.wheel, 10)
				return KEY_SPACE if not turn else (KEY_RIGHT if turn < 6 else KEY_LEFT)
			if s.transcript.has(-1):
				return KEY_TAB
		"proof":
			if s.original != s.copy:
				return KEY_LEFT
			if s.column != s.error_col:
				return KEY_SPACE
	return KEY_ENTER
