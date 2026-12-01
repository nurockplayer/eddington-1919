class_name V2StoryScript
extends RefCounted
## Rewritten high-tension, zero-fourth-wall-break Traditional Chinese screenplay
## for the 3-act vertical slice (Cambridge 1917 -> Príncipe 1919 -> Darkroom & London).
## Zero "time compressed / game model / reconstructed portrait" meta-disclaimers in dialogue!

const K := "v2.speaker.kit"
const A := "v2.speaker.ashby"
const E := "v2.speaker.eddington"
const C := "v2.speaker.cottingham"
const YOU := "v2.speaker.player"
const ARCSECOND := "「″」念角秒，是量天上一丁點距離用的。"


# ===========================================================================
# ACT 1: CAMBRIDGE, OCTOBER 1917 (RAINY NIGHT)
# ===========================================================================

static func act1_opening() -> Array:
	return [
		{"s": "", "t": "v2.story.cambridge.opening.rain"},
		{"s": "", "t": "v2.story.cambridge.opening.kit_enters"},
		{"s": K, "t": "v2.story.cambridge.opening.tea_offer",
			"key": "opening_tea", "choices": [
				"v2.story.cambridge.opening.tea_sip",
				"v2.story.cambridge.opening.tea_share",
			],
			"then": [
				[{"s": K, "t": "v2.story.cambridge.opening.tea_sip_reply"}],
				[{"s": K, "t": "v2.story.cambridge.opening.tea_share_reply"}],
			]},
		{"s": "", "t": "v2.story.cambridge.opening.assistant_work"},
		{"s": K, "t": "v2.story.cambridge.opening.empty_seats"},
		{"s": K, "t": "v2.story.cambridge.opening.rain_record",
			"key": "opening_room", "choices": [
				"v2.story.cambridge.opening.room_record",
				"v2.story.cambridge.opening.room_listen",
			],
			"then": [
				[{"s": K, "t": "v2.story.cambridge.opening.room_record_reply"}],
				[{"s": K, "t": "v2.story.cambridge.opening.room_listen_reply"}],
			]},
		{"s": K, "t": "v2.story.cambridge.opening.neds_tracing"},
		{"s": K, "t": "v2.story.cambridge.opening.how_tracings_work"},
		{"s": K, "t": "v2.story.cambridge.opening.last_tracing"},
	]


static func act1_empty_desk() -> Array:
	return [
		{"s": "", "t": "v2.story.cambridge.empty_desk.neds_desk"},
		{"s": K, "t": "v2.story.cambridge.empty_desk.room_feels_large"},
	]


static func act1_kit_hint(aligned: bool, found_speck: bool) -> Array:
	if not aligned:
		return [
			{"s": K, "t": "v2.story.cambridge.kit_hint.mirrored_number"},
			{"s": K, "t": "v2.story.cambridge.kit_hint.flip_and_rotate"},
		]
	if not found_speck:
		return [
			{"s": K, "t": "v2.story.cambridge.kit_hint.find_speck"},
		]
	return [
		{"s": K, "t": "v2.story.cambridge.kit_hint.keep_question_mark"},
	]


static func act1_gramophone(playing: bool) -> Array:
	if playing:
		return [
			{"s": "", "t": "v2.story.cambridge.gramophone.needle_down"},
			{"s": K, "t": "v2.story.cambridge.gramophone.sent_from_america"},
		]
	return [{"s": "", "t": "v2.story.cambridge.gramophone.needle_up"}]


static func act1_climax_clash(speck_found: bool) -> Array:
	var seq: Array = [
		{"s": "", "t": "v2.story.cambridge.climax.visitors_arrive"},
		{"s": A, "t": "v2.story.cambridge.climax.chart_question"},
		{"s": YOU, "t": "v2.story.cambridge.climax.report_alignment"},
	]
	if speck_found:
		seq.append({"s": YOU, "t": "v2.story.cambridge.climax.speck_seen"})
	else:
		seq.append({"s": YOU, "t": "v2.story.cambridge.climax.speck_unseen"})
	var eclipse := {"s": E, "t": "v2.story.cambridge.climax.total_eclipse"}
	var comparison := {"s": E, "t": "v2.story.cambridge.climax.compare_photographs"}
	var sheet := {"s": E, "t": "v2.story.cambridge.climax.sheet_analogy"}
	seq.append_array([
		{"s": A, "t": "v2.story.cambridge.climax.keep_question_mark"},
		{"s": E, "t": "v2.story.cambridge.climax.invite_to_hear"},
		{"s": A, "t": "v2.story.cambridge.climax.neptune"},
		{"s": A, "t": "v2.story.cambridge.climax.neds_empty_chair"},
		{"s": E, "t": "v2.story.cambridge.climax.bending_starlight"},
		{"s": E, "t": "v2.story.cambridge.climax.coin_at_distance"},
		{"s": A, "t": "v2.story.cambridge.climax.how_to_see_it"},
		{"s": E, "t": "v2.story.cambridge.climax.light_question",
			"key": "light_question", "choices": [
				"v2.story.cambridge.climax.daylight_stars",
				"v2.story.cambridge.climax.original_positions",
				"v2.story.cambridge.climax.why_double",
			],
			"then": [[eclipse, comparison], [comparison, eclipse], [sheet, eclipse, comparison]]},
		{"s": A, "t": "v2.story.cambridge.climax.dyson_expedition"},
		{"s": E, "t": "v2.story.cambridge.climax.turn_the_paper"},
		{"s": E, "t": "v2.story.cambridge.climax.honest_question_mark"},
		{"s": A, "t": "v2.story.cambridge.climax.sign_ledger",
			"key": "bet_1917", "choices": [
				"v2.story.cambridge.climax.bet_no_bend",
				"v2.story.cambridge.climax.bet_half",
				"v2.story.cambridge.climax.bet_full",
				"v2.story.cambridge.climax.bet_blank",
			],
			"then": [
				[{"s": A, "t": "v2.story.cambridge.climax.reply_no_bend"}],
				[{"s": A, "t": "v2.story.cambridge.climax.reply_half"}],
				[{"s": A, "t": "v2.story.cambridge.climax.reply_full"}],
				[{"s": A, "t": "v2.story.cambridge.climax.reply_blank"}],
			]},
		{"s": K, "t": "v2.story.cambridge.climax.kit_on_signing"},
		{"s": A, "t": "v2.story.cambridge.climax.brass_loupe"},
		{"s": "", "t": "v2.story.cambridge.climax.workbook"},
		{"s": K, "t": "v2.story.cambridge.climax.equator_sky"},
	])
	return seq


# ===========================================================================
# VOYAGE INTERLUDE (3 COPPERPLATE CARDS: A NOTE, A WORKBOOK, A BLANK PAGE)
# ===========================================================================

static func interlude_cards() -> Array:
	return [
		{
			"plate": "res://assets/art/plates/cambridge_exterior.jpg",
			"date": "v2.voyage.tribunal.date",
			"title": "v2.voyage.tribunal.title",
			"body": "v2.voyage.tribunal.body",
		},
		{
			"plate": "res://assets/art/plates/cargo_steamer.jpg",
			"date": "v2.voyage.workbook.date",
			"title": "v2.voyage.workbook.title",
			"body": "v2.voyage.workbook.body",
		},
		{
			"plate": "res://assets/art/plates/sundy_arrival.jpg",
			"date": "v2.voyage.blank_page.date",
			"title": "v2.voyage.blank_page.title",
			"body": "v2.voyage.blank_page.body",
		},
	]


# ===========================================================================
# ACT 2: PRÍNCIPE CAMP & 302-SECOND TOTALITY STATION
# ===========================================================================

## The cost comes first; the instruments are taught by the warm-up and the
## console. Players who start here get the stake Cambridge would have given.
static func act2_arrival(from_cambridge: bool) -> Array:
	var seq: Array = [{"s": E, "t": "v2.story.principe.arrival.two_years"}]
	if not from_cambridge:
		seq.append_array([
			{"s": E, "t": "v2.story.principe.arrival.starlight"},
			{"s": E, "t": "v2.story.principe.arrival.dyson"},
		])
	seq.append({"s": C, "t": "v2.story.principe.arrival.clockmaker"})
	return seq


## What the player may write on the dated page. All three are true; London
## reads the chosen one back word for word.
const KIT_PAGE_LINES := [
	"v2.story.principe.page.white_fire",
	"v2.story.principe.page.watched_the_star",
	"v2.story.principe.page.leave_blank",
]


static func act2_post_totality(exposed_count: int, good_count: int, spoiled_count: int, from_cambridge: bool) -> Array:
	var seen: String
	var onward: String
	if exposed_count == 0:
		seen = "v2.story.principe.debrief.no_plates"
		onward = "v2.story.principe.debrief.blank_record"
	elif exposed_count == 1:
		seen = "v2.story.principe.debrief.only_plate_sunlit" if spoiled_count > 0 else "v2.story.principe.debrief.only_one_plate"
		onward = "v2.story.principe.debrief.into_darkroom"
	elif spoiled_count > 0 and good_count == 0:
		seen = L.t("v2.story.principe.debrief.last_plate_sunlit") % exposed_count
		onward = "v2.story.principe.debrief.let_developer_tell"
	elif good_count >= 2:
		seen = L.t("v2.story.principe.debrief.compare_plates") % exposed_count
		onward = "v2.story.principe.debrief.wait_for_development"
	else:
		seen = L.t("v2.story.principe.debrief.clouded_plates") % exposed_count
		onward = "v2.story.principe.debrief.into_darkroom"
	var asking := "v2.story.principe.debrief.ask_kit_page" if from_cambridge else "v2.story.principe.debrief.ask_workbook"
	var wanted := "v2.story.principe.debrief.write_for_kit" if from_cambridge else "v2.story.principe.debrief.write_for_cambridge"
	return [
		{"s": "", "t": "v2.story.principe.debrief.sunlight"},
		{"s": C, "t": seen},
		{"s": E, "t": asking,
			"key": "kit_page", "choices": KIT_PAGE_LINES},
		{"s": E, "t": wanted},
		{"s": E, "t": onward},
	]


# ===========================================================================
# ACT 3: DARKROOM, TELEGRAPH & LONDON 1919 EPILOGUE
# ===========================================================================

## What the player wrote in the 1917 ledger, in the words used at the Cambridge table.
const LEDGER_TERMS := ["v2.ledger.no_bend", "v2.ledger.half", "v2.ledger.full"]
const BET_WORDS := ["不彎", "彎一半", "彎足"]


static func act3_darkroom_intro(plate_count: int, has_gaps: bool, bet_1917: int = -1) -> Array:
	if plate_count == 0:
		return [
			{"s": E, "t": "v2.story.darkroom.intro.shutter_stayed_closed" if has_gaps else "v2.story.darkroom.intro.no_plates"},
			act3_telegram_readers(bet_1917)[0],
			{"s": E, "t": "v2.story.darkroom.intro.empty_handoff"},
		]
	var count := "v2.story.darkroom.intro.single_plate" if plate_count == 1 else L.t("v2.story.darkroom.intro.multiple_plates") % plate_count
	return [
		{"s": "", "t": "v2.story.darkroom.intro.room"},
		{"s": "", "t": count},
		{"s": E, "t": "v2.story.darkroom.intro.developer"},
	]


## Before any measuring: the ledger comes back, then the two plates are laid
## over each other the way the player turned Ned's tracing in Cambridge.
static func act3_after_develop(usable_count: int, bet_1917: int = -1) -> Array:
	if usable_count == 0:
		var lines := [
			{"s": E, "t": "v2.story.darkroom.develop.clouded"},
			{"s": E, "t": "v2.story.darkroom.develop.no_figure"},
			act3_telegram_readers(bet_1917)[0],
		]
		if bet_1917 >= 0:
			lines.insert(1, {"s": "", "t": "v2.story.darkroom.develop.clouded_ned"})
		return lines
	var ledger: String
	var overlay := "v2.story.darkroom.develop.oxford_ned"
	if bet_1917 < 0:
		ledger = "v2.story.darkroom.ledger.standalone"
		overlay = "v2.story.darkroom.develop.oxford_arcseconds"
	else:
		if bet_1917 >= LEDGER_TERMS.size():
			ledger = "v2.story.darkroom.ledger.blank"
		else:
			ledger = L.t("v2.story.darkroom.ledger.player") % L.t(LEDGER_TERMS[bet_1917])
	var count := "v2.story.darkroom.develop.single_usable" if usable_count == 1 else L.t("v2.story.darkroom.develop.multiple_usable") % usable_count
	return [
		{"s": E, "t": count},
		{"s": E, "t": ledger},
		{"s": E, "t": overlay},
	]


## Played once, when the player first goes to the Oxford plate and back.
static func act3_first_blink(bet_1917: int = -1) -> Array:
	var jump := "v2.story.darkroom.blink.jump_ned" if bet_1917 >= 0 else "v2.story.darkroom.blink.jump"
	return [
		{"s": YOU, "t": jump},
		{"s": E, "t": "v2.story.darkroom.blink.half_or_full"},
		{"s": E, "t": "v2.story.darkroom.blink.ruler"},
	]


## Played once, the first time the player leaves a plate out of the result.
static func act3_plate_excluded(bet_1917: int = -1) -> Array:
	if bet_1917 < 0:
		return [{"s": E, "t": "v2.story.darkroom.exclude.standalone"}]
	return [{"s": E, "t": "v2.story.darkroom.exclude.cambridge"}]


## Who will read the cable. Said before the key is pressed.
static func act3_telegram_readers(bet_1917: int = -1) -> Array:
	if bet_1917 < 0:
		return [{"s": E, "t": "這封電報先到倫敦，戴森桌上。他會把它印出來，劍橋天文台的人都會讀到。每一個字都得是我們站得住的。"}]
	return [{"s": E, "t": "這封電報先到戴森桌上，他會把它印出來。Kit 會在劍橋讀到，Ashby 先生也會。每一個字都得是我們站得住的。"}]


## Replies say what the cable sets in motion. They never grade the player.
static func act3_telegram_response(grade_res: Dictionary, telegram_id: String, bet_1917: int, reason_id := "") -> Array:
	var fit: int = int(grade_res.get("fit", 1))
	var clean: bool = bool(grade_res.get("clean", true))
	var seq: Array = []

	match telegram_id:
		"confirmed":
			if fit == 2:
				seq.append({"s": E, "t": "發出去了。戴森會照這一句印。等巴西索布拉爾的數字到了，兩邊的照片要擺在同一張桌上。"})
			else:
				seq.append({"s": E, "t": "發出去了。回程的船上我們得想好：Ashby 先生問「哪一張照片說的」，我們怎麼答。"})
		"hopeful":
			if fit == 2:
				if bet_1917 >= 0:
					seq.append({"s": E, "t": "「隔著雲，有希望。」這是你在劍橋畫的那個問號。這次它要發到倫敦去。"})
				else:
					seq.append({"s": E, "t": "「隔著雲，有希望。」這是一個老實畫下的問號。這次它要發到倫敦去。"})
				if not clean:
					seq.append({"s": E, "t": "回劍橋以後，我們得一張張交代：看清了什麼，哪些照片沒算進去。別人要能跟著查一遍。"})
			else:
				seq.append({"s": E, "t": "我也想發這一句。可是照片給的比這少一點。回去以後，這少的一點要由我們自己說出來。"})
		"undecided":
			if fit == 2:
				seq.append({"s": E, "t": "「隔著雲，星少，未定。」大西洋另一邊還有一隊人。這句話是留給他們接下去的。"})
			else:
				seq.append({"s": E, "t": "發出去了。照片其實比這句話多說了一點。那一點，回倫敦再攤在桌上給人看。"})
		"none":
			if fit == 2:
				seq.append({"s": E, "t": "「全是雲，無結果。」兩年，兩片海，換這幾個字。"})
				seq.append({"s": E, "t": "空白也是紀錄。戴森印出來的，會是今天真正的天空。"})
			else:
				seq.append({"s": E, "t": "架上還有星點能量。這封電報說的比照片少。回去以後，這些照片還是得拿出來給大家看。"})

	var basis := ""
	match reason_id:
		"measured":
			if grade_res.reason_ok:
				basis = "我們量到的範圍容得下「彎足」，容不下「彎一半」。先把這個範圍留在簿上，等兩隊的底片能放在一起再核對。"
			else:
				basis = "「容得下彎足，容不下彎一半」這句，手上的讀數還撐不起來。"
		"uncertain":
			basis = "我們這一站的紀錄先留著，等巴西的底片到了，再把兩邊的紀錄攤在一起。"
		"corona":
			basis = "太陽外頭那圈白光再清楚，也量不出星點挪了多遠。"
		"nostars":
			if not grade_res.reason_ok:
				basis = "架上還有找得齊五顆星的底片，不能說雲把星全遮住了。"
		"trailed":
			if grade_res.reason_ok:
				basis = "星點拖成了短線，讀數可能因此偏小。等我們查過鐘走得快慢，再談這個數字。"
			else:
				basis = "眼下還不能把讀數的差異歸到那座鐘上。"
	if not basis.is_empty():
		seq.append({"s": E, "t": basis})
	if bet_1917 >= 0:
		var line := "那一行空白" if bet_1917 >= BET_WORDS.size() else "「%s」" % BET_WORDS[bet_1917]
		seq.append({"s": "", "t": "你合上工作簿。1917 年那個雨夜留在帳本上的%s還在，Ashby 先生的簽名也在。旁邊多了普林西比 5 月 29 日的觀測紀錄。窗外漸漸泛白。" % line})
	return seq


# ===========================================================================
# LONDON, NOVEMBER 1919
# ===========================================================================

static func london_report() -> String:
	return "戴森把兩處的照片並排放在桌上：巴西的索布拉爾，西非的普林西比。隔著一整片海，兩處量出來的，都比「彎一半」更靠近「彎足」。"


## Ashby adds beside his own 1917 line; he never erases it. What he adds
## depends on what the player's plates could say, not on politeness.
static func london_ashby_addition(evidence: String, telegram_id: String, bet_1917: int) -> String:
	match evidence:
		"favors_e":
			if bet_1917 < 0:
				return "我押錯了。照片是你拍的，我一張一張看過了。"
			return "我押錯了。照片是你拍的，我用那支放大鏡看過了。"
		"none":
			if telegram_id == "none":
				return "你帶回來的是雲，你也只寫了雲。巴西的照片我看了。我改。"
			return "你帶回來的是雲。巴西的照片我看了。我改。"
		"favors_half":
			return "你的照片靠我這一邊。巴西的不靠，而巴西那天是晴的。我改。"
	return "你的照片還說不準。巴西的說得準。兩個地方指著同一邊。我改。"


static func london_page_read(kit_page: int, bet_1917: int) -> Array:
	var page := L.t(KIT_PAGE_LINES[kit_page])
	if bet_1917 < 0:
		return [L.t("v2.story.london.page_read.workbook") % page, "「坐下。從雨開始講。」"]
	return [
		L.t("v2.story.london.page_read.kit") % page,
		"Kit 把手搭在你的椅背上。「椅子還在窗邊。坐下，從雨開始講。」",
		"Ned 那張 14 號星圖收在抽屜裡。紙上的問號還在。",
	]


static func london_player_annotation(bet: int, evidence: String, verdict: int) -> Array:
	var entry := "你那行一直留著空白。" if bet == BET_WORDS.size() else "你那行寫的是「%s」。" % BET_WORDS[bet]
	var report := "遠征隊公布的數字較靠近「彎足」。"
	if bet == 2:
		report = "遠征隊公布的數字靠著你押的那一邊。"
	elif bet < 2:
		report = "遠征隊公布的數字朝另一邊去了，較靠近「彎足」。"
	var plate_note: String
	match evidence:
		"none":
			plate_note = "我手上的底片沒有量出結果。"
		"favors_e":
			plate_note = "我在普林西比量到的，偏向「彎足」。"
		"favors_half":
			plate_note = "我在普林西比量到的，偏向「彎一半」。"
		"ambiguous":
			plate_note = "我在普林西比的讀數，還不足以定下彎了多少。"
	if verdict == 0:
		plate_note = "我手上的讀數只容得下「不彎」，還得再查。"
	return [
		{"s": A, "t": entry + report},
		{"s": YOU, "t": "我把筆移到原來那行旁邊。", "key": "london_annotation", "choices": [
			plate_note,
			"遠征隊公布的結果，較靠近「彎足」。",
		]},
	]
