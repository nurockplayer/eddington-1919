extends RefCounted


static func next_key(a) -> Key:
	if a.s.solved:
		return KEY_ENTER
	for j in a.DIALS[a.s.case]:
		var change: int = -a.OFFSET[a.s.case][j] * a.s.direction - a.s.dials[j]
		if change != 0:
			if a.s.cursor != j:
				return KEY_TAB
			return KEY_LEFT if change < 0 else KEY_RIGHT
	if a.s.case == 4 and a.s.omit != a.s.drop:
		return KEY_T
	return KEY_ENTER
