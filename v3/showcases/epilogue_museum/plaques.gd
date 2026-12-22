extends RefCounted

const LOCALES := ["zh_TW", "en", "ja", "zh_CN"]

# Each plaque has a short wayfinding title, a display heading, and its inscription.
const ENTRIES := {
	"zh_TW": [
		["展廳", "1919 年的回聲", "1919 年 5 月 29 日，兩支隊伍在大西洋兩岸等待同一場日全食。短短幾分鐘的黑暗，改變了人類對重力的理解。"],
		["遠征地球儀", "跨越大西洋的兩支隊伍", "兩隊從利物浦同船出發，在馬德拉分道揚鑣。金線標出主要停靠點，並在倫敦重逢於同一份科學報告。"],
		["《泰晤士報》", "科學革命", "1919 年 11 月 7 日，《泰晤士報》報導前一晚的聯合會議。展出的報紙將原刊於第 12 版的標題重新排成頭版。"],
		["紀念章", "十二枚遠征紀念章", "從校準儀器到發表結果，十二枚黃銅紀念章記錄了這趟遠征的關鍵時刻。"],
		["日食底片", "玻璃上的星光", "普林西比測得 1.61″，索布拉爾的四英寸望遠鏡測得 1.98″。兩者皆為換算至太陽邊緣的星光偏折角。"],
	],
	"en": [
		["Gallery", "Echoes of 1919", "On 29 May 1919, two parties waited on opposite sides of the Atlantic for the same eclipse. A few minutes of darkness changed how we understand gravity."],
		["Voyages", "Two routes across the Atlantic", "The parties sailed together from Liverpool and parted at Madeira. The gold lines mark the main stops and reunite in London, where the results were presented."],
		["The Times", "Revolution in science", "On 7 November 1919, The Times reported the previous evening’s joint meeting. This exhibition edition sets the headline from page 12 on a reconstructed front page."],
		["Medals", "Twelve expedition milestones", "From aligning instruments to publishing the results, twelve sculpted brass medals trace the expedition’s milestones."],
		["Glass plates", "Starlight on glass", "Príncipe yielded 1.61″ and the Sobral four-inch instrument yielded 1.98″. Both figures express the deflection of starlight at the Sun’s limb."],
	],
	"ja": [
		["展示室", "1919 年の残響", "1919 年 5 月 29 日、二つの観測隊が大西洋の両岸で同じ皆既日食を待った。数分の闇が、重力への理解を変えた。"],
		["遠征地球儀", "大西洋を渡った二つの航路", "両隊はリヴァプールを同じ船で出発し、マデイラで別れた。金の線は主な経由地と、結果を発表したロンドンを結ぶ。"],
		["タイムズ紙", "科学の革命", "1919 年 11 月 7 日、タイムズ紙は前夜の合同会合を報じた。この展示版は、12 面に載った見出しを一面に再構成したもの。"],
		["記念メダル", "遠征を刻む十二枚のメダル", "観測機器の調整から成果の公表まで、十二枚の真鍮メダルが遠征の節目を刻む。"],
		["日食乾板", "ガラスに残る星の光", "プリンシペでは 1.61″、ソブラルの 4 インチ望遠鏡では 1.98″。いずれも太陽の縁に換算した星の光の偏向角。"],
	],
	"zh_CN": [
		["展厅", "1919 年的回声", "1919 年 5 月 29 日，两支队伍在大西洋两岸等待同一场日全食。短短几分钟的黑暗，改变了人类对引力的理解。"],
		["远征地球仪", "跨越大西洋的两支队伍", "两队从利物浦乘同一艘船出发，在马德拉分开。金线标出主要停靠点，两队的观测结果最终在伦敦一起公布。"],
		["《泰晤士报》", "科学革命", "1919 年 11 月 7 日，《泰晤士报》报道了前一晚的联合会议。展出的报纸将原刊于第 12 版的标题重新排成头版。"],
		["纪念章", "十二枚远征纪念章", "从校准仪器到公布结果，十二枚黄铜纪念章记录了这次远征的重要时刻。"],
		["日食底片", "玻璃上的星光", "普林西比测得 1.61″，索布拉尔的四英寸望远镜测得 1.98″。两项数值均为换算至太阳边缘的星光偏折角。"],
	],
}

const GALLERY := {
	"zh_TW": "皇家天文展廳", "en": "Royal Astronomical Gallery",
	"ja": "王立天文学展示室", "zh_CN": "皇家天文展厅",
}

const CONTROLS := {
	"zh_TW": ["L 語言", "空白鍵 導覽", "導覽中", "G／拖曳地球儀"],
	"en": ["L Language", "Space Tour", "Tour playing", "G / Drag globe"],
	"ja": ["L 言語", "Space ツアー", "ツアー再生中", "G／ドラッグで回転"],
	"zh_CN": ["L 语言", "空格 导览", "导览中", "G／拖动地球仪"],
}

const STOPS := {
	"zh_TW": ["劍橋", "利物浦", "馬德拉", "普林西比", "索布拉爾", "倫敦"],
	"en": ["Cambridge", "Liverpool", "Madeira", "Príncipe", "Sobral", "London"],
	"ja": ["ケンブリッジ", "リヴァプール", "マデイラ", "プリンシペ", "ソブラル", "ロンドン"],
	"zh_CN": ["剑桥", "利物浦", "马德拉", "普林西比", "索布拉尔", "伦敦"],
}

const DATES := {
	"zh_TW": ["遠征準備", "3 月 8 日", "3 月 12 日", "5 月 29 日", "5 月 29 日", "11 月 6 日"],
	"en": ["Preparations", "8 March", "12 March", "29 May", "29 May", "6 November"],
	"ja": ["遠征準備", "3 月 8 日", "3 月 12 日", "5 月 29 日", "5 月 29 日", "11 月 6 日"],
	"zh_CN": ["远征准备", "3 月 8 日", "3 月 12 日", "5 月 29 日", "5 月 29 日", "11 月 6 日"],
}
