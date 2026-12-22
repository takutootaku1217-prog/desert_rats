extends RefCounted
## One source of truth for the preview. Every callable operation first builds
## a fresh, immutable-by-convention offer with its entire hypothetical result.
## No quote touches the current state. A commit recalculates the quote on receipt.
const C=preload("config.gd")
var state:Dictionary=C.start()
var busy:=false

static func time_of(m:int)->String:
	return "%02d:%02d"%[floori((m%1440)/60.0),m%60]

static func date_of(m:int)->String:
	return "%d日目  %s"%[floori(m/1440.)+1,time_of(m)]

static func value(v:float)->String:
	return str(int(v)) if is_equal_approx(roundf(v),v) else "%.1f"%v

static func minutes(m:int)->String:
	if m>=60:
		return "%d時間"%floori(m/60.)+("%d分"%(m%60) if m%60 else "")
	return "%d分"%m

static func label(k:String)->String:
	return C.ITEM_NAMES.get(k,k)

static func bundle(items:Dictionary,qty:=1,joiner:="  ")->String:
	var arr:Array[String]=[]
	for k in items:arr.append("%s ×%d"%[label(k),int(items[k])*qty])
	return joiner.join(arr)

func available(k:String,src:Dictionary={})->int:
	var s=state if src.is_empty() else src
	return maxi(0,int(s.bag.get(k,0))-(C.ORDER_COUNT if s.order==k else 0))

func mass(src:Dictionary={})->int:
	var s=state if src.is_empty() else src
	var total:=0
	for k in C.WEIGHTS:total+=int(C.WEIGHTS[k])*int(s.bag[k])
	for k in C.MODS:
		if s.mods[k]:total+=int(C.MODS[k].weight)
	return total

func stats(src:Dictionary={})->Dictionary:
	var s=state if src.is_empty() else src
	var power:int=(C.WHEEL_SPEED if s.mods.wheels else C.SPEED)+(C.BOOST if s.mods.turbo else 0)
	var rate:float=float(C.WHEEL_RATE if s.mods.wheels else 100)*float(C.TURBO_RATE if s.mods.turbo else 100)/100.0
	var armor:=C.DEFENSE if s.mods.plate else 0
	var cargo=C.LOAD.duplicate(true)
	if s.mods.winch:
		for key in C.EXTRA_LOAD:cargo[key]+=C.EXTRA_LOAD[key]
	return {"speed":power,"fuel_rate":rate,"defense":armor,"cargo":cargo,
		"burn":ceili(C.RUN.fuel*rate*.01),"damage":maxi(0,C.RUN.hull-armor),
		"duration":ceili(float(C.RUN.minutes*C.SPEED)/power),"mass":mass(s)}

func left(k:String)->int:
	return maxi(0,int(state.nodes.get(k,0))-int(state.time))

func _metric(q:Dictionary,title:String,before:float,after:float,better_low:=false,unit:=""):
	q.rows.append([title,before,after,better_low,unit])

func _cost(q:Dictionary,d:Dictionary,n:=1):
	for k in d:q.take[k]=int(d[k])*n

func _plus(q:Dictionary,d:Dictionary,n:=1):
	for k in d:q.give[k]=int(d[k])*n

func _quote(q:Dictionary,t:Dictionary)->String:
	var a:String=q.a
	var k:String=q.k
	var n:int=q.n
	if n<1 or n>99:return "数量は1〜99です"
	if n!=1 and a not in ["buy","sell","cash","smelt"]:return "一度に一つずつ確定してください"
	if a in ["restore","depot","trip","cancel","deliver"] and k!="":return "操作を選び直してください"
	match a:
		"buy","sell":
			var buy:=a=="buy"
			var prices:Dictionary=C.BUY.merged(C.EXTRAS) if buy else C.SELL.merged(C.SURPLUS)
			if not prices.has(k):return "取扱いのない品です"
			q.cost=int(prices[k])*n*(1 if buy else -1)
			q.name=label(k)
			q.button="購入する" if buy else "売却する"
			q.note=("%s  1個 %d Cr"%["購入" if buy else "売却",prices[k]])
			if k=="recovery_winch":
				q.note="車庫で装着できる回収装置です。"
				if t.bag[k]>0 or t.mods.winch:
					_metric(q,"所持数",t.bag[k],t.bag[k])
					q.cost=0
					return "すでに装着済みです" if t.mods.winch else "ウインチは1台だけ持てます"
				if n!=1:return "ウインチは1台だけ持てます"
				q.take.iron_ore=C.WINCH_ORE
			if buy:q.give[k]=n
			else:q.take[k]=n
			_metric(q,"所持数",t.bag[k],int(t.bag[k])+(n if buy else -n),false," 個")
			q.result="%sを%d個%s。%s%d Cr"%[label(k),n,"購入" if buy else "売却","−" if buy else "＋",absi(q.cost)]
		"order":
			if not k in ["wood","stone"]:return "納品先がありません"
			if t.order!="":return "先に引き受けた依頼があります"
			t.order=k
			q.name=label(k)+"を納める"
			q.button="引き受ける"
			q.note="合計%d個を取り置きます。納品で%d Cr。取消もできます。"%[C.ORDER_COUNT,C.ORDER_REWARD]
			q.result="%sを%d個、商店に取り置きました"%[label(k),C.ORDER_COUNT]
			if t.bag[k]<C.ORDER_COUNT:q.result="%sが集まったら交易商店へ"%label(k)
		"cancel","deliver":
			if t.order=="":return "依頼がありません"
			var m:String=t.order
			t.order=""
			q.name=label(m)+"の納品"
			if a=="cancel":
				q.button="取り置きをやめる"
				q.note="素材は手元に残ります。"
				q.result="取り置きを解除しました"
			else:
				q.take[m]=C.ORDER_COUNT
				q.cost=-C.ORDER_REWARD
				q.button="納めて報酬を受け取る"
				q.note="商店の依頼品をまとめて渡します。"
				q.result="%sを%d個納品。＋%d Cr"%[label(m),C.ORDER_COUNT,C.ORDER_REWARD]
		"restore":
			q.name="旧給油所の復旧"
			q.note="橋の流木と石で復旧。給油25あたり8から6 Crになります。"
			q.cost=C.RESTORE_CR
			q.button="資材を渡して直す"
			q.result="給油所が営業再開。25ごとに6 Crで給油できます"
			if t.fixed:return "復旧済みです"
			_cost(q,C.RESTORE)
			t.fixed=true
		"cash","stock","depot":
			if a=="depot":
				if not t.fixed:return "先に給油所を復旧してください"
				k="fuel"
			if not C.PARTS.has(k):return "部位を選んでください"
			var is_fuel:=k=="fuel"
			var value:int=t.fuel if is_fuel else t.parts[k]
			var cap:=C.MAX_TANK if is_fuel else C.MAX_HP
			var change:=mini(cap-value,C.UNIT*n)
			var supply:="fuel" if is_fuel else "repair_kit"
			var next:=value+change
			q.name="燃料補給" if is_fuel else C.PARTS[k]+"の修理"
			q.button="給油する" if is_fuel else "修理する"
			q.note="最大%d回復。実際に増えた分だけ支払います。"%(C.UNIT*n)
			if a=="stock":
				q.take[supply]=1
				q.button=label(supply)+"を使う"
				q.note="舟の備蓄を1つ使います。上限を超えた分は残りません。"
			else:
				q.cost=ceili(float(change*(C.LOCAL_FUEL if a=="depot" else C.CASH))/float(C.UNIT))
				if a=="depot":
					q.name="給油所で補給"
					q.note="復旧割引が適用されます。25補給で6 Cr。"
			if is_fuel:t.fuel=next
			else:t.parts[k]=next
			q.result="%sが %d → %d に回復"%[C.PARTS[k],value,next]
			_metric(q,C.PARTS[k],value,next)
			if change<=0:return "満タンです" if is_fuel else "修理の必要はありません"
		"rest":
			if not C.SLEEP.has(k):return "過ごし方を選び直してください"
			var spec:Dictionary=C.SLEEP[k]
			q.cost=spec.cr
			q.dt=spec.minutes
			if q.dt<0:
				q.dt=posmod(C.MORNING-int(t.time),1440)
				if q.dt==0:q.dt=1440
			q.name=spec.name
			q.note=spec.info
			q.button={"meal":"食事する","short":"休む","night":"宿泊する","bench":"座って休む"}[k]
			if k=="meal":q.take.ration=C.MEALS
			var total:=0
			for i in 3:
				var value:int=t.tired[i]
				t.tired[i]=maxi(0,value-int(spec.ease))
				_metric(q,C.CREW[i],value,t.tired[i],true)
				total+=value-int(t.tired[i])
			q.result="疲労回復　%s"%("　".join(q.rows.map(func(v):return "%s %d→%d"%[v[0],v[1],v[2]])))
			if total==0:
				if k!="bench":return "みんな元気です"
				q.result="中庭で過ごしました。%s"%date_of(t.time+q.dt)
		"install":
			if not C.MODS.has(k):return "部品を選んでください"
			var mod:Dictionary=C.MODS[k]
			q.name=mod.name
			q.note=mod.info
			q.button="取り付ける" if k=="winch" else ("製作して装着" if k=="plate" else "改造する")
			if t.mods[k]:return "装着済みです"
			q.cost=C.FEES[k]
			q.dt=C.FIT_MINUTES
			_cost(q,mod.req)
			var b=stats(t)
			t.mods[k]=true
			var f=stats(t)
			if k=="plate":
				_metric(q,"防御",b.defense,f.defense)
				_metric(q,"車体の損傷",b.damage,f.damage,true)
			elif k=="winch":
				_metric(q,"木材回収",b.cargo.wood,f.cargo.wood)
				_metric(q,"鉱石回収",b.cargo.iron_ore,f.cargo.iron_ore)
			else:
				_metric(q,"最高速",b.speed,f.speed)
				_metric(q,"燃料消費",b.fuel_rate,f.fuel_rate,true,"%")
				_metric(q,"所要時間",b.duration,f.duration,true," 分")
			_metric(q,"部品重量",0,mod.weight,true)
			q.result="%sを装着　%s %d → %d　%s %s%s → %s%s"%[mod.name,q.rows[0][0],q.rows[0][1],q.rows[0][2],q.rows[1][0],value(q.rows[1][1]),q.rows[1][4],value(q.rows[1][2]),q.rows[1][4]]
		"gather":
			if not C.CACHE.has(k):return "回収先を選び直してください"
			var spec:Dictionary=C.CACHE[k]
			q.name=spec.name
			q.note=spec.info
			q.button="資材を回収する"
			q.dt=C.HARVEST_MINUTES
			_plus(q,spec.items)
			q.result="回収　"+bundle(q.give)
			if left(k)>0:return "次の回収まで "+minutes(left(k))
			t.nodes[k]=t.time+q.dt+C.REFRESH
			t.tired[0]=mini(100,t.tired[0]+C.HARVEST_TIRED)
		"smelt":
			if k!="iron":return "鉄鉱石だけを精錬できます"
			q.name="鉄の精錬"
			q.note="鉄鉱石1個と車体の燃料%dで、鉄1個を作ります。"%C.ORE_FUEL
			q.button="精錬する"
			q.take.iron_ore=n
			q.give.iron=n
			q.dt=C.PROCESS_MINUTES*n
			t.fuel-=C.ORE_FUEL*n
			q.result="鉄を%d個、積み込みました"%n
			_metric(q,"鉄",state.bag.iron,t.bag.iron+n)
			_metric(q,"燃料",state.fuel,t.fuel)
			if t.fuel<0:return "車体の燃料が足りません"
		"orchard":
			if not C.RECIPES.has(k):return "作業を選び直してください"
			var recipe:Dictionary=C.RECIPES[k]
			q.name=recipe.name
			q.note=recipe.text
			q.cost=recipe.price
			q.dt=recipe.time
			q.button=recipe.verb
			_cost(q,recipe.take)
			_plus(q,recipe.give)
			if k=="break":
				if t.tired.max()==0:return "みんな元気です"
				for i in 3:
					var tired:int=t.tired[i]
					t.tired[i]=maxi(0,tired-10)
					_metric(q,C.CREW[i],tired,t.tired[i],true)
				q.result="香りのいいお茶で、三人の疲れがとれました"
			else:
				_metric(q,"食料",t.bag.ration,t.bag.ration+recipe.give.ration)
				q.result="%s　食料 ＋%d"%[recipe.name,recipe.give.ration]
			if k=="pick":
				if left("citrus")>0:return "次の収穫まで "+minutes(left("citrus"))
				t.nodes.citrus=t.time+q.dt+C.REFRESH
		"trip","journey":
			if a=="trip":k="jade"
			if not C.ROUTES.has(k):return "行き先を選んでください"
			var route:Dictionary=C.ROUTES[k]
			var st=stats(t)
			q.name=route.name
			q.note=route.memo
			q.button="日帰りで出発"
			q.dt=ceili(float(route.time*C.SPEED)/st.speed)
			_plus(q,route.load)
			if t.mods.winch:
				for item in C.EXTRA_LOAD:q.give[item]=q.give.get(item,0)+C.EXTRA_LOAD[item]
			t.fuel-=ceili(route.burn*st.fuel_rate*.01)
			t.parts.hull-=maxi(0,route.wear[0]-st.defense)
			t.parts.drive-=route.wear[1]
			t.parts.machine-=route.wear[2]
			for i in 3:t.tired[i]=mini(C.MAX_FATIGUE,t.tired[i]+route.tired)
			t.trips+=1
			t.visits[k]+=1
			q.result="%sから帰着　"%route.name+bundle(q.give)
			_metric(q,"燃料",state.fuel,t.fuel)
			for name in t.parts:
				_metric(q,C.PARTS[name],state.parts[name],t.parts[name])
			if t.fuel<0:return "往復の燃料が不足。車庫で給油しよう"
			if t.parts.values().min()<=0:return "車庫で修理してから出発しよう"
			if state.tired.max()+route.tired>C.MAX_FATIGUE:return "仲間が疲れています。宿で休もう"
		_:return "操作を選び直してください"
	return ""

func quote(a:String,k:String="",n:int=1)->Dictionary:
	var t=state.duplicate(true)
	var q:Dictionary={"a":a,"k":k,"n":n,"ok":false,"name":"","note":"","button":"確定","result":"",
		"cost":0,"dt":0,"take":{},"give":{},"rows":[],"reason":"","rev":state.rev,"next":{}}
	var reason:=_quote(q,t)
	for key in q.take:
		var usable:int=t.bag[key] if a=="deliver" else available(key)
		if reason=="" and usable<q.take[key]:
			reason=label(key)+"を納品用に取り置き中" if usable<t.bag[key] else label(key)+"が%d個不足"%int(q.take[key]-usable)
		t.bag[key]-=q.take[key]
	for key in q.give:t.bag[key]+=q.give[key]
	t.credits-=q.cost
	t.time+=q.dt
	if reason=="" and t.credits<0:reason="お金が%d Cr足りません"%(-t.credits)
	if reason=="" and mass(t)>C.CAPACITY:reason="積載量を%d超過。商店で売ろう"%(mass(t)-C.CAPACITY)
	t.rev+=1
	q.reason=reason
	q.ok=reason.is_empty()
	q.next=t
	return q

func commit(ticket:Dictionary)->bool:
	if busy or ticket.get("rev")!=state.rev or not ticket.get("ok",false):return false
	if not ticket.get("a") is String or not ticket.get("k") is String or not ticket.get("n") is int:return false
	var fresh:=quote(ticket.a,ticket.k,ticket.n)
	if not fresh.ok or fresh!=ticket:return false
	busy=true
	state=fresh.next.duplicate(true)
	busy=false
	return true
