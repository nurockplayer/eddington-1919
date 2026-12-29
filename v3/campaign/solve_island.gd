extends RefCounted
## Authored examples for the input test only. The instrument accepts any valid
## balance, continuous optical path or set of exposure intervals.

const BENCH := [
	[2, -2], [-2, 2, 1], [1, -2, 1, -2], [2, -1, 2, 3],
	[0, 0, 2], [1, 1, 0, 0, 1, 1], [1, 2, 1, 0, 0, 2, 2],
	[1, 1, 0, 2, 0, 0, 0, 1, 1]
]
const WINDOWS := [
	[[7, 15]], [[6, 13], [19, 28]], [[4, 14], [21, 29]], [[5, 12], [17, 26], [31, 39]]
]
const ANCHOR := [-1, -1, 0, 1]


static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	var step: int = s.step
	var at: int = s.at
	if step == 12:
		return KEY_ENTER
	if step < 8:
		var goal: Array = BENCH[step]
		if s.positions == goal:
			return KEY_ENTER
		if s.positions[at] == goal[at]:
			return KEY_SPACE if step < 4 else KEY_RIGHT
		if step < 4:
			return KEY_LEFT if s.positions[at] > goal[at] else KEY_RIGHT
		return KEY_SPACE
	var forecast := step - 8
	var windows: Array = WINDOWS[forecast]
	if ANCHOR[forecast] != s.anchor:
		return KEY_T if at == ANCHOR[forecast] else KEY_TAB
	if s.positions == windows:
		return KEY_ENTER
	var pair: Array = s.positions[at]
	var want: Array = windows[at]
	if pair == want:
		return KEY_TAB
	# When two intervals are disjoint, extend the leading end first.
	var edge := 1 if pair[0] == want[0] or pair[1] <= want[0] else 0
	if s.mode != edge + 1:
		return KEY_SPACE
	return KEY_LEFT if pair[edge] > want[edge] else KEY_RIGHT
