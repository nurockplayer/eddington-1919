extends RefCounted

# The left and right page headings for each act.
const SPREADS := {
	"en": [["Act I · Cambridge", "Notes"], ["Act II · The voyage", "Predictions at the limb"],
		["Act III · Príncipe", "Plate register"], ["Act IV · The darkroom", "Measured deflection"]],
	"ja": [["第1幕 · ケンブリッジ", "備考"], ["第2幕 · 航海", "太陽の縁での予測"],
		["第3幕 · プリンシペ島", "乾板台帳"], ["第4幕 · 暗室", "測定した偏向"]],
	"zh_TW": [["第一幕 · 劍橋", "備註"], ["第二幕 · 航海", "日緣偏折預測"],
		["第三幕 · 普林西比島", "底片登記冊"], ["第四幕 · 暗房", "實測偏折"]],
	"ko": [["제1막 · 케임브리지", "비고"], ["제2막 · 항해", "태양 가장자리의 예측"],
		["제3막 · 프린시페섬", "건판 기록부"], ["제4막 · 암실", "측정한 편향"]],
}

const OBSERVATIONS := {
	"en": ["The observatory dome opened.", "The dividers spanned the gap to Aldebaran.",
		"Totality ended at third contact.", "The plates are measured. The stars have moved.",
		"Newton 0.87″     Einstein 1.75″"],
	"ja": ["天文台のドームが開いた。", "ディバイダーでアルデバランまでの間隔を取った。",
		"第3接触で皆既が終わった。", "乾板の測定を終えた。星の位置がずれていた。",
		"ニュートン 0.87″     アインシュタイン 1.75″"],
	"zh_TW": ["天文台的圓頂已開啟。", "以分規量出至畢宿五的間距。",
		"第三接觸時，全食結束。", "底片量畢，星光確實偏移了。",
		"牛頓 0.87″     愛因斯坦 1.75″"],
	"ko": ["천문대의 돔이 열렸다.", "디바이더로 알데바란까지의 간격을 쟀다.",
		"제3접촉에서 개기일식이 끝났다.", "건판 측정을 마쳤다. 별의 위치가 달라졌다.",
		"뉴턴 0.87″     아인슈타인 1.75″"],
}

# Journal title, plate, transmission, open action, close action.
const LABELS := {
	"en": ["Field journal", "Plate", "Transmission", "Open journal", "Close journal"],
	"ja": ["観測日誌", "乾板", "透過率", "日誌を開く", "日誌を閉じる"],
	"zh_TW": ["遠征日誌", "底片", "透光率", "打開日誌", "合上日誌"],
	"ko": ["관측 일지", "건판", "투과율", "일지 열기", "일지 닫기"],
}
