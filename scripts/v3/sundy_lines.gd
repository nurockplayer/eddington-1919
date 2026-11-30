extends RefCounted
## v3 Sundy dialogue: zh-TW primary with English beneath.
## Lines marked STORY_V3_REVIEW are the §3.3 samples; the rest are short
## working lines written for this prototype.

const E := "愛丁頓"
const C := "科廷漢姆"
const NARRATOR := ""

# key: [speaker, zh, en]
const LINES := {
	# STORY_V3_REVIEW §3.3
	"open_e": [E, "兩年，兩片海，換五分鐘。現在只剩一件事歸我們管：雲一開，手不要抖。",
		"Two years and two seas, for five minutes. Only one thing is still ours to decide: when the cloud opens, steady hands."],
	# STORY_V3_REVIEW §3.3
	"open_c": [C, "我修了一輩子的鐘，沒有一座肯為我停。今天這座更不會。來，先讓你的手認得這只發條。",
		"I've mended clocks all my life and not one has ever stopped for me. Today's won't either. Come, let your hands learn this spring first."],
	"practice_done": [E, "就是這樣。快門開著，玻璃就在收光——雲也一起收進去。",
		"That's it. While the shutter is open the glass takes in light, and the cloud with it."],
	"holder_in": [C, "一號匣，到底了。現在等太陽。", "Holder one, home. Now we wait for the Sun."],
	"count_90": [C, "九十秒。", "Ninety seconds."],
	"count_60": [C, "還有一分鐘。", "One minute."],
	"count_30": [C, "三十秒。坡上的人都停手了。", "Thirty seconds. The men on the slope have stopped."],
	"count_10": [C, "十秒——", "Ten—"],
	"drive_steady": [C, "走速穩了，就這樣別動。", "The drive's steady. Leave it there."],
	"covered": [E, "太陽全遮住了。抬頭。", "The Sun is covered. Look up."],
	# STORY_V3_REVIEW §3.3
	"birds": [C, "……鳥不叫了。", "...The birds have stopped."],
	"left_4": [C, "還剩四分鐘。", "Four minutes left."],
	"left_3": [C, "三分鐘。", "Three minutes."],
	"left_2": [C, "兩分鐘。", "Two minutes."],
	"left_1": [C, "一分鐘。", "One minute."],
	"gap": [E, "左邊的雲在變薄——準備拉板。", "The cloud on the left is thinning. Ready the slide."],
	"slip": [C, "濕氣，齒輪又打滑了——把指針拉回來！", "Damp. The gear's slipped again. Bring the pointer back!"],
	"opened": [C, "開了。穩住。", "Open. Hold steady."],
	"closed": [E, "闔上。換片。", "Closed. Change the plate."],
	"change": [E, "換片，四秒，等我推到底。", "Changing. Four seconds, let me push it home."],
	# STORY_V3_REVIEW §3.3
	"watch_cloud": [E, "別看我，看雲。", "Don't watch me, watch the cloud."],
	"light_back": [C, "陽光要回來了！闔上快門！", "The light's coming back! Close the shutter!"],
	# STORY_V3_REVIEW §3.3
	"after": [NARRATOR, "陽光回來了。你聽見海，然後才聽見自己的呼吸。",
		"The sunlight is back. You hear the sea, and only then your own breathing."],
	# STORY_V3_REVIEW §3.3
	"kit_ask": [E, "我沒看到日食。五分鐘都在換底片，只抬了兩次頭。你呢？Kit 那一頁，你要寫什麼？",
		"I didn't see the eclipse. Five minutes changing plates; I looked up twice. And you? What goes on Kit's page?"],
	# STORY_V3_REVIEW §3.3
	"kit_done": [E, "寫下來。Kit 要的就是這個。", "Write it down. That's what Kit wants."],
}

# STORY_V3_REVIEW §3.3: three honest answers, including "I didn't look up".
# English as given by edd-lead 2026-12-01 JST; stored under `kit_page_line`.
const KIT_CHOICES := [
	["天黑得像有人把蓋子闔上。雲的邊上有一圈白火。", "It went dark as if someone closed a lid. A ring of white fire at the cloud's edge."],
	["我沒抬頭。我看的是白點和雲縫。", "I didn't look up. I watched the white dot and the cloud gaps."],
	["先空著。等照片洗出來再寫。", "Leave it blank. I'll write once the plates are developed."],
]

const RECEIPT_CLASSES := {
	"clear_stars": ["星點清楚", "clear stars"],
	"thin_cloud": ["薄雲", "thin cloud"],
	"smear": ["糊掉", "smear"],
	"empty": ["空白", "empty"],
}

const HINTS := {
	"practice": "練習：拉一次快門　[空白鍵]",
	"holder": "把一號底片匣推進槽　[R]",
	"skip": "[Enter] 略過排練",
	"trim": "微調走速，讓指針停在綠區　[A / D]",
	"locked": "",
	"look": "",
	"work": "快門 [空白鍵]　換片 [R]　走速 [A / D]　按住抬頭 [W]",
	"close_first": "先闔上快門，才能抬頭",
	"close_last": "闔上最後一片快門　[空白鍵]",
	"kit": "[1] [2] [3] 選一個",
	"again": "[Enter] 再看一次同一片天空",
}
