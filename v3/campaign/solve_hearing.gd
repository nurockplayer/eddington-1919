extends RefCounted

const SPANS := [[1,4],[0,5],[2,3]]
const PRINTS := [[0,3],[1,5],[2,4]]
const WIDTHS := [2,2,3,7]
const CABINET := [0,1,2,3,3]


static func next_key(activity) -> Key:
	var s: Dictionary = activity.s
	var step: int = s.step
	var at: int = s.at
	if step == 8:
		return KEY_ENTER
	if step < 3 or step == 7:
		var goal: Array = SPANS[step] if step < 3 else PRINTS[s.round]
		if step < 3 and s.model != step:
			return KEY_TAB
		if (at in goal) != (at in s.pins) and (at in s.pins or s.pins.size() < 2):
			return KEY_SPACE
		return KEY_ENTER if goal[0] in s.pins and goal[1] in s.pins else KEY_RIGHT
	if step == 3:
		if s.widths == WIDTHS:
			return KEY_ENTER
		if s.widths[at] == WIDTHS[at]:
			return KEY_SPACE
		return KEY_LEFT if s.widths[at] > WIDTHS[at] else KEY_RIGHT
	if step == 4:
		var goal := [0,2 if s.seed % 2 else -2]
		if s.foci == goal:
			return KEY_ENTER
		if s.foci[at] == goal[at]:
			return KEY_SPACE
		return KEY_LEFT if s.foci[at] > goal[at] else KEY_RIGHT
	var targets: Array = CABINET if step == 5 else [0,1,4 if s.reading.n == 0 else 3]
	var entries: Array = s.files if step == 5 else s.rulers
	if entries == targets:
		return KEY_ENTER
	return KEY_RIGHT if entries[at] == targets[at] else KEY_SPACE
