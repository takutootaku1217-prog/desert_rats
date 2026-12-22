extends RefCounted
## Prices/weights follow the db33a853 distribution's first-town profile.
## All of these are still prototype values. Sections marked LOCAL are specific
## to the town preview and intentionally do not affect a production save.
const CREW=["ネズ吉","ニコ","モモ"]
const ITEM_NAMES={
	"ration":"食料","wood":"木材","stone":"石","iron_ore":"鉄鉱石","iron":"鉄","hide":"皮",
	"repair_kit":"修理板","fuel":"燃料缶","machine_parts":"機械部品","meat":"生肉","recovery_winch":"回収ウインチ"
}
const WEIGHTS={"wood":4,"stone":6,"iron_ore":8,"iron":6,"hide":1,"ration":1,"repair_kit":4,"fuel":4,"machine_parts":4,"meat":2,"recovery_winch":8}
const CAPACITY=360
const CASH=8
const UNIT=25
const MAX_FATIGUE=100
const MAX_TANK=100
const MAX_HP=100
const BUY={"ration":4,"repair_kit":8,"fuel":8,"machine_parts":4,"meat":5,"recovery_winch":3}
const SELL={"wood":2,"stone":2,"iron_ore":3,"hide":2,"machine_parts":3,"meat":2}
const WINCH_ORE=1
const ORDER_COUNT=6
const ORDER_REWARD=24
const RESTORE={"wood":4,"stone":2}
const RESTORE_CR=12
const PARTS={"fuel":"燃料","hull":"車体","drive":"走行装置","machine":"加工設備"}
const MODS={
	"plate":{"name":"鉄板装甲","weight":20,"req":{"iron":3,"hide":2},"up":"防御","icon":"armor_plate_kit","info":"鉄板を加工し、両側に取り付けます。装着後は固定です。"},
	"turbo":{"name":"補助ターボ","weight":20,"req":{"iron":18,"hide":2},"up":"動力","icon":"fuel","info":"最高速が上がり、帰りが早くなります。燃料は多めに使います。"},
	"winch":{"name":"回収ウインチ","weight":8,"req":{"recovery_winch":1},"up":"回収","icon":"recovery_winch","info":"重い資材も引き上げられます。装置は交易商店で購入できます。"},
	"wheels":{"name":"長距離ホイール","weight":8,"req":{"iron":6},"up":"足回り","icon":"machine_parts","info":"燃料の消費を抑えます。最高速は下がります。"}
}
const DEFENSE=4
const SPEED=200
const WHEEL_SPEED=100
const BOOST=25
const TURBO_RATE=135
const WHEEL_RATE=90
const ORE_FUEL=3
## LOCAL — first minute and abbreviated town day. No production reservations.
const START={"credits":84,"time":620,"fuel":54,"parts":{"hull":68,"drive":82,"machine":74},
	"tired":[61,42,77],"bag":{"wood":0,"stone":0,"iron_ore":3,"iron":6,"hide":3,"ration":8,"repair_kit":1,"fuel":1,"machine_parts":2,"meat":1,"recovery_winch":0}}
const EXTRAS={"wood":4,"stone":4,"iron_ore":6,"iron":8,"hide":5}
# Trial-only salvage counter: leave a way out of a hold filled with provisions.
const SURPLUS={"iron":3,"ration":2,"fuel":4,"repair_kit":4}
const FEES={"plate":8,"turbo":16,"winch":0,"wheels":6}
const FIT_MINUTES=30
const PROCESS_MINUTES=5
const SLEEP={
	"short":{"name":"ひと休み","cr":6,"minutes":120,"ease":35,"info":"2時間、全員で休みます。"},
	"meal":{"name":"みんなで食事","cr":0,"minutes":40,"ease":24,"info":"舟の食料を3つ使い、みんなで温かい食卓を囲みます。"},
	"night":{"name":"一晩泊まる","cr":18,"minutes":-1,"ease":100,"info":"朝8時まで泊まり、全員の疲れがとれます。"},
	"bench":{"name":"中庭のベンチ","cr":0,"minutes":180,"ease":12,"info":"3時間過ごすと、街の採取場所もまた利用できます。"}
}
const CACHE={
	"bridge":{"name":"橋の流れ着き場","items":{"wood":4,"stone":2},"info":"橋に流れ着いた古材と石を引き上げます。給油所の復旧に使えます。"},
	"wood":{"name":"川辺の流木","items":{"wood":6},"info":"木材は売却や納品、設備の復旧に使えます。"},
	"mine":{"name":"鉄の露頭","items":{"iron_ore":4},"info":"精錬とウインチの購入に使います。"},
	"stone":{"name":"石積み跡","items":{"stone":6},"info":"余った石は商店に納められます。"}
}
const REFRESH=180
const HARVEST_MINUTES=15
const HARVEST_TIRED=3
const RUN={"minutes":110,"fuel":12,"hull":8,"drive":3,"machine":5,"tired":18}
const LOAD={"wood":4,"stone":3,"iron_ore":3,"hide":1,"machine_parts":1}
const EXTRA_LOAD={"wood":2,"iron_ore":2}
const MEALS=3
const MORNING=480
const DARK=1080

static func start()->Dictionary:
	var s=START.duplicate(true)
	s["rev"]=0
	s["fixed"]=false
	s["mods"]={"plate":false,"turbo":false,"winch":false,"wheels":false}
	s["order"]=""
	s["trips"]=0
	s["nodes"]={"bridge":0,"wood":0,"stone":0,"mine":0,"citrus":0}
	s["visits"]={"jade":0,"tree":0,"bones":0}
	s["stamps"]={"inn":false,"glass":false,"mill":false,"garage":false,"market":false,"cabin":false}
	s["visitors"]={"yellow":false,"pico":false,"punch":false,"carry":false,"eco":false}
	return s


# Minamo only. "jade" carries the earlier preview's cost estimate and basic cargo.
const LOCAL_FUEL=6
const RECIPES={
	"pick":{"name":"完熟みかん","price":0,"time":20,"give":{"ration":2},"take":{},"verb":"収穫する","text":"丘の木から食べごろの実を摘み、食料にします。"},
	"jam":{"name":"旅の保存食","price":2,"time":30,"give":{"ration":3},"take":{"meat":1},"verb":"加工する","text":"生肉と丘の香草で、日持ちのする燻製を作ります。"},
	"break":{"name":"柑橘のお茶","price":3,"time":20,"give":{},"take":{},"verb":"お茶を飲む","text":"みかんの皮を使ったお茶で全員の疲労を10ずつ回復します。"}
}
const ROUTES={
	"jade":{"name":"翡翠の谷","load":LOAD,"time":110,"burn":12,"wear":[8,3,5],"tired":18,"memo":"緑の橋のたもとで石と鉱石を集めます。"},
	"bones":{"name":"巨骨の草原","load":{"wood":2,"iron_ore":6,"machine_parts":3,"hide":2},"time":145,"burn":16,"wear":[10,5,6],"tired":22,"memo":"崩れた水道橋の下で古い機械部品を探します。"},
	"tree":{"name":"巨樹の森床","load":{"wood":7,"stone":1,"ration":3,"meat":2},"time":90,"burn":9,"wear":[6,3,3],"tired":14,"memo":"光る茸の小道を抜け、香木と食料を集めます。"}
}
