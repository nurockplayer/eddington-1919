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
# VOYAGE INTERLUDE (FIVE WORKBOOK PAGES)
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
			"plate": "res://assets/art/plates/funchal-v1.jpg",
			"date": "v2.voyage.funchal.date",
			"title": "v2.voyage.funchal.title",
			"body": "v2.voyage.funchal.body",
		},
		{
			"plate": "res://assets/art/plates/principe_santo_antonio-v1.jpg",
			"date": "v2.voyage.principe.date",
			"title": "v2.voyage.principe.title",
			"body": "v2.voyage.principe.body",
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

## The cost and the bend come first. Direct starts also get the observing brief.
static func act2_arrival(from_cambridge: bool) -> Array:
	var seq: Array = [
		{"s": E, "t": "v2.story.principe.arrival.two_years"},
		{"s": E, "t": "v2.story.principe.arrival.twice_the_bend"},
	]
	if not from_cambridge:
		seq.append({"s": E, "t": "v2.story.principe.arrival.dyson"})
	seq.append({"s": C, "t": "v2.story.principe.arrival.clockmaker"})
	return seq


## What the player may write on the dated page. All three are true; London
## reads the chosen one back word for word.
const KIT_PAGE_LINES := [
	"v2.story.principe.page.white_fire",
	"v2.story.principe.page.watched_the_star",
	"v2.story.principe.page.leave_blank",
]


static func act2_post_totality(exposed_count: int, good_count: int, spoiled_count: int, from_cambridge: bool, holder_changed: bool) -> Array:
	var seen: String
	var seen_args := []
	var onward: String
	if exposed_count == 0:
		seen = "v2.story.principe.debrief.no_plates"
		onward = "v2.story.principe.debrief.blank_record"
	elif exposed_count == 1:
		if spoiled_count > 0:
			seen = "v2.story.principe.debrief.only_plate_sunlit"
		elif holder_changed:
			seen = "v2.story.principe.debrief.only_one_plate"
		else:
			seen = "v2.story.principe.debrief.holder_unchanged"
		onward = "v2.story.principe.debrief.into_darkroom"
	elif spoiled_count > 0 and good_count == 0:
		seen = "v2.story.principe.debrief.last_plate_sunlit"
		onward = "v2.story.principe.debrief.let_developer_tell"
	elif good_count >= 2:
		seen = "v2.story.principe.debrief.compare_plates"
		onward = "v2.story.principe.debrief.wait_for_development"
	else:
		seen = "v2.story.principe.debrief.clouded_plates"
		onward = "v2.story.principe.debrief.into_darkroom"
	if exposed_count > 1:
		seen_args = [exposed_count]
	var asking := "v2.story.principe.debrief.ask_kit_page" if from_cambridge else "v2.story.principe.debrief.ask_workbook"
	var wanted := "v2.story.principe.debrief.write_for_kit" if from_cambridge else "v2.story.principe.debrief.write_for_cambridge"
	return [
		{"s": "", "t": "v2.story.principe.debrief.sunlight"},
		{"s": C, "t": seen, "args": seen_args},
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
	var count := "v2.story.darkroom.intro.single_plate" if plate_count == 1 else "v2.story.darkroom.intro.multiple_plates"
	return [
		{"s": "", "t": "v2.story.darkroom.intro.room"},
		{"s": "", "t": count, "args": [] if plate_count == 1 else [plate_count]},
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
	var ledger_args := []
	var overlay := "v2.story.darkroom.develop.oxford_ned"
	if bet_1917 < 0:
		ledger = "v2.story.darkroom.ledger.standalone"
		overlay = "v2.story.darkroom.develop.oxford_arcseconds"
	else:
		if bet_1917 >= LEDGER_TERMS.size():
			ledger = "v2.story.darkroom.ledger.blank"
		else:
			ledger = "v2.story.darkroom.ledger.player"
			ledger_args = [LEDGER_TERMS[bet_1917]]
	var count := "v2.story.darkroom.develop.single_usable" if usable_count == 1 else "v2.story.darkroom.develop.multiple_usable"
	return [
		{"s": E, "t": count, "args": [] if usable_count == 1 else [usable_count]},
		{"s": E, "t": ledger, "args": ledger_args},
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
		return [{"s": E, "t": "v2.story.telegram.readers.standalone"}]
	return [{"s": E, "t": "v2.story.telegram.readers.cambridge"}]


## Replies say what the cable sets in motion. They never grade the player.
static func act3_telegram_response(grade_res: Dictionary, telegram_id: String, bet_1917: int, reason_id := "") -> Array:
	var fit: int = int(grade_res.get("fit", 1))
	var clean: bool = bool(grade_res.get("clean", true))
	var seq: Array = []

	match telegram_id:
		"confirmed":
			if fit == 2:
				seq.append({"s": E, "t": "v2.story.telegram.confirmed.fit"})
			else:
				seq.append({"s": E, "t": "v2.story.telegram.confirmed.overclaim"})
		"hopeful":
			if fit == 2:
				if bet_1917 >= 0:
					seq.append({"s": E, "t": "v2.story.telegram.hopeful.cambridge"})
				else:
					seq.append({"s": E, "t": "v2.story.telegram.hopeful.standalone"})
				if grade_res.get("measured_count", 0) == 1:
					seq.append({"s": E, "t": "v2.story.telegram.hopeful.one_plate"})
				if not clean:
					seq.append({"s": E, "t": "v2.story.telegram.hopeful.selection"})
			else:
				seq.append({"s": E, "t": "v2.story.telegram.hopeful.overclaim"})
		"undecided":
			if fit == 2:
				seq.append({"s": E, "t": "v2.story.telegram.undecided.fit"})
			else:
				seq.append({"s": E, "t": "v2.story.telegram.undecided.underclaim"})
		"none":
			if fit == 2:
				seq.append({"s": E, "t": "v2.story.telegram.none.fit"})
				seq.append({"s": E, "t": "v2.story.telegram.none.blank_record"})
			else:
				seq.append({"s": E, "t": "v2.story.telegram.none.underclaim"})

	var basis := ""
	match reason_id:
		"measured":
			basis = "v2.story.telegram.basis.measured"
		"uncertain":
			basis = "v2.story.telegram.basis.uncertain"
		"corona":
			basis = "v2.story.telegram.basis.corona"
		"trailed":
			basis = "v2.story.telegram.basis.trailed"
	if not basis.is_empty():
		seq.append({"s": E, "t": basis})
	if bet_1917 >= 0:
		if bet_1917 < LEDGER_TERMS.size():
			seq.append({"s": "", "t": "v2.story.telegram.close.signed", "args": [LEDGER_TERMS[bet_1917]]})
		else:
			seq.append({"s": "", "t": "v2.story.telegram.close.blank"})
	return seq


# ===========================================================================
# LONDON, NOVEMBER 1919
# ===========================================================================

## Ashby adds beside his own 1917 line; he never erases it. What he adds
## depends on what the player's plates could say, not on politeness.
static func london_ashby_addition(evidence: String, telegram_id: String, bet_1917: int) -> String:
	match evidence:
		"favors_e":
			if bet_1917 < 0:
				return L.t("v2.story.london.ashby.plates")
			return L.t("v2.story.london.ashby.glass")
		"none":
			if telegram_id == "none":
				return L.t("v2.story.london.ashby.cloud_wire")
			return L.t("v2.story.london.ashby.cloud")
		"favors_half":
			return L.t("v2.story.london.ashby.half")
	return L.t("v2.story.london.ashby.ambiguous")


static func london_page_read(kit_page: int, bet_1917: int) -> Array:
	var page := L.t(KIT_PAGE_LINES[kit_page])
	if bet_1917 < 0:
		return [L.t("v2.story.london.page_read.workbook") % page, L.t("v2.story.london.closing.workbook_rain")]
	return [
		L.t("v2.story.london.page_read.kit") % page,
		L.t("v2.story.london.closing.kit_rain"),
		L.t("v2.story.london.closing.ned"),
	]


static func london_player_annotation(bet: int, evidence: String, verdict: int) -> Array:
	var entry := func():
		return L.t("v2.story.london.annotation.blank") if bet == LEDGER_TERMS.size() else (
			L.t("v2.story.london.annotation.bet") % L.t(LEDGER_TERMS[bet]))
	var report := "v2.story.london.annotation.published_default"
	if bet == 2:
		report = "v2.story.london.annotation.published_agrees"
	elif bet < 2:
		report = "v2.story.london.annotation.published_differs"
	var plate_note: String
	match evidence:
		"none":
			plate_note = "v2.story.london.annotation.no_result"
		"favors_e":
			plate_note = "v2.story.london.annotation.full"
		"favors_half":
			plate_note = "v2.story.london.annotation.half"
		"ambiguous":
			plate_note = "v2.story.london.annotation.ambiguous"
	if verdict == 0:
		plate_note = "v2.story.london.annotation.no_bend"
	return [
		{"s": A, "t": report, "args": [entry]},
		{"s": YOU, "t": "v2.story.london.annotation.prompt", "key": "london_annotation", "choices": [
			plate_note,
			"v2.story.london.annotation.published",
		]},
	]
