extends RefCounted
## Optional margin notes, one observation or worked example at a time.
## No input is sent and none of the player's settings are altered.

static func explain(id: String, task) -> String:
	var s: Dictionary = task.s
	if s.get("done", false) or s.get("solved", false) or s.get("projected", false):
		return "這一頁已經核對過了，確認後繼續。"
	match id:
		"cambridge":
			match s.stage:
				task.ORIENT:
					return task.orient_example()
				task.WALK:
					var stars: Array = task.trail()
					for i in s.picks.size():
						if s.picks[i] != stars[i]:
							return "從第 %d 點開始有出入。先撤回到這裡，沿箭頭重新連線。" % (i + 1)
					if s.picks.size() < stars.size():
						return "從北針朝上的描圖往下找。下一個折角在星 %02d。" % (stars[s.picks.size()] + 1)
					return "路徑對上了，可以核對整張描圖。"
				task.REPAIR:
					if s.inspecting:
						for i in task.faults():
							if i not in s.picks:
								return "讓放大鏡停在星 %02d，交替看兩張片。這一處值得圈起來。" % (i + 1)
						return "你圈出了所有疑點，現在可以核對。"
					return "從上往下依序調回每條刻度的中線。輪到下一根螺桿時，再看四角的偏移。"
				task.FIT:
					var expected: Array = task.training()
					return "艾許比的試算　·　日緣偏折 %+.3f″，每半徑伸縮 %+.3f″。看看七段誤差線是否都交到金線。" % [expected[0] * 1.75 / 8, expected[1] * 0.035]
				task.ANCHORS:
					return "試試星 10 和星 12，兩者都夠亮。把分規拉開，再讀跨度。"
		"voyage":
			match task.mode():
				"pilotage":
					var key: Key = task.pilot_key()
					for control in task.controls():
						if control[0] == key:
							return "基特指著燈柄。「下一手試試『%s』。再看看水往哪裡走。」" % control[1]
				"choice":
					if s.choice == "late":
						return task.hint()
					return task._options()[task.s.pick].effect + "　兩種選擇都能繼續航行。"
				"route":
					var leg := first_leg(task)
					if leg.is_empty():
						return "從這裡已經無法繞過礁石。退回前一更，再查看海圖。"
					return "船長在海圖上指了一條路。這一更用%s，舵朝%s。每走一更，再看下一股洋流。" % [
						"加煤" if leg[1] else "常速", ["左舷", "正前", "右舷"][leg[0]+1]]
				"trim":
					if task.number() == 0:
						return "由左至右試放懷錶、鉛錘、星圖、墨水、鏡座。兩舷力矩都是九。"
					var side := "光罩、工具" if task.list_bias() < 0 else "工具、光罩"
					return "從左邊開始　·　棉紙、鐵座、鉛錘、發條、%s、木架。發條與光罩一樣重，可以互換。" % side
				"fix":
					if s.reverse:
						return "亮星左右顛倒，先翻面。再調角度，讓兩條最長的邊平行。"
					for j in s.knobs.size():
						if s.knobs[j] != 0:
							return "校正%s　·　%s %d 格，然後檢查下一軸。" % [task.KNOB[j], "減少" if s.knobs[j] > 0 else "增加", absi(s.knobs[j])]
					return "每顆亮星都在金圈內，可以記下方位。"
		"island":
			if s.step < 4:
				return "柯廷罕的草稿　·　依甲乙丙丁順序，從零點數到 " + ["+2、−2", "−2、+2、+1", "+1、−2、+1、−2", "+2、−1、+2、+3"][s.step] + "。氣泡回到中心就能鎖緊。"
			if s.step < 8:
				var marks: Array = [[0,0,2], [1,1,0,0,1,1], [1,2,1,0,0,2,2], [1,1,0,2,0,0,0,1,1]][s.step-4]
				for i in marks.size():
					if s.positions[i] != marks[i]:
						return "試走柯廷罕畫的光路　·　把第 %02d 座鏡調成「%s」，看看燈光往哪裡走。" % [i + 1, ["右端較高", "左端較高", "放平直通"][marks[i]]]
				return "光路接通了，試著驗光。"
			if s.step < 12:
				return "用這些開板與收片時刻試算　·　" + ["7 至 15 秒。", "6 至 13、19 至 28 秒。", "4 至 14、21 至 29 秒。沙包壓第一張。", "5 至 12、17 至 26、31 至 39 秒。沙包壓第二張。"][s.step-8]
		"laboratory":
			for j in task.DIALS[s.case]:
				var delta: int = -task.OFFSET[s.case][j] * s.direction - s.dials[j]
				if delta:
					return "試轉「%s」　·　從現在的刻度%s %d 格，留意內圈和外圈的變化。" % [task.LETTERS[j], "增加" if delta > 0 else "減少", absi(delta)]
			if s.case == 4:
				return "第 %d 號星旁邊有一滴藥液，請把它圈起來再核對。" % (s.drop + 1)
			return "八個點都已經落回基準，試著檢驗。"
		"variables":
			match s.stage:
				task.CLOUD:
					var pair: Array = task.clouds()
					return "把比較星也變暗的兩次圈起來。對照錶上 %s 和 %s。" % [task._clock(pair[0]*30), task._clock(pair[1]*30)]
				task.WINTER: return "先按一刻鐘一格調到七個半小時。二月的資料只能給出近似值。"
				task.WATCH: return "初差調成 %d 分，再把走差調成每兩小時增加 2 分。" % (-5 - s.seed % 3)
				task.SEASON: return "從七個半小時再加一分鐘，將兩組點對準二月的曲線。"
				task.DATE: return "把散頁放在九月 %d 日。切換差距，看星點是否回到橫線上。" % (task.undated() - 211)
				task.CALENDAR: return "從上往下數，試著圈出第 %d、%d、%d 夜。" % task.gaps().map(func(i): return i+1)
		"signals":
			match s.stage:
				"splice":
					if s.reversed[s.strip]:
						return "這一條的缺口由右到左才對得上，先把紙帶掉頭。"
					var delta: int = s.offset[s.strip]
					return "試把亮框的紙帶往%s移 %d 格。" % ["左" if delta > 0 else "右", absi(delta)] if delta else "這條的缺口已經對準了。接合時若還有空隙，就檢查另一條。"
				"read": return "紅框裡是 %s。轉到相同數字，再拓印到目前的格子裡。" % task.slip()[s.field]
				"proof": return "對照%s的原稿。只需更正%s一欄。" % [task.STATIONS[s.copy], task.COLUMNS[s.error_col]]
		"hearing":
			if s.step < 3:
				return "第 %d 片　·　夾起%s，選「%s」，比對銅框裡的數字。" % [s.step + 1, ["乙和戊", "甲和己", "丙和丁"][s.step], task.MODELS[s.step]]
			match s.step:
				3: return "依序試試 2、2、3、7 格。哪一架的星像半寬在日食時變了？"
				4: return "甲鏡焦面對準玻璃。乙鏡要%s兩格，星距才會落在校準值上。" % ("加長" if s.seed % 2 else "縮短")
				5: return "四吋鏡是主證，普林西比為輔證，失焦的攝星鏡另存。手簿和會場示意都歸到模擬。"
				6: return "兩筆史料先後用 0.12″ 和 0.30″。" + ("你的手簿用模擬兩倍標準差。" if s.reading.n else "你的手簿沒有讀數，選缺測。")
				7: return ["夾上兩張星距圖，讓聽眾看到一段變長、一段縮短。", "先看甲乙星像，再用焦面光路說明成因。", "把兩地史料和本局手簿並排放映。"][s.round]
	return task.hint()


# Only consults the chart, stream and coal already in view.
static func first_leg(a) -> Array:
	var s: Dictionary = a.s
	var queue := [[s.x, s.row, s.fuel, []]]
	var visited := {}
	while not queue.is_empty():
		var branch: Array = queue.pop_front()
		var xyz := Vector3i(branch[0], branch[1], branch[2])
		if visited.has(xyz):
			continue
		visited[xyz] = true
		for steam in [false, true]:
			for rudder in [0, -1, 1]:
				var step: Dictionary = a.course(xyz.x, xyz.y, xyz.z, rudder, steam)
				if not step.ok:
					continue
				var first: Array = [rudder, steam] if branch[3].is_empty() else branch[3]
				if step.tile == "@":
					return first
				queue.append([xyz.x + 1, step.row, step.fuel, first])
	return []
