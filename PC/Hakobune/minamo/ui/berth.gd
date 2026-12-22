extends "res://minamo/ui/counter.gd"
## Static geometry inspector independent of inventory or reservations. Building
## cut, roof and empty captures all use one camera, light and mesh transform.
const FIT_PARTS=["inside","open","empty"]
const FIT_LABELS=["入庫した姿","屋根を外す","空の車庫"]
const FIT_NOTE=[
	"南の進入路から、左右の履帯を整備レールに合わせて入ります。",
	"屋根と手前の壁を外した断面図です。奥の梁と車体の間も確認できます。",
	"二本のレールの間が床下の点検口。車体の右手には部品を置く足場があります。"]
var layout_view:=0
var clearance:Dictionary
var vehicle_plates={}
func fit_chart(at:Vector2,w:float):
	var x=at.x
	var y=at.y
	var shape=clearance.physical
	var extra=clearance.margins
	paper(area(x,y,w,439))
	img("cabin",Vector2(x+43,y+46),44)
	tx("水門前の車庫",area(x+75,y+24,w-96,43),26,INK,-1,BOOK)
	starline(x+19,x+w-19,y+83,FAINT,4.)
	var gap=w-38
	var dim=["幅","長さ","高さ"]
	var where=["片側","前後","上"]
	tx("車体",area(x+21,y+93,gap*.24,35),17,TEA,-1)
	tx("実寸",area(x+20+.21*gap,y+93,gap*.319,35),17,TEA,1)
	tx("最小の余裕",area(x+20+.529*gap,y+93,gap*.462,35),17,TEA,1)
	for i in 3:
		var v=y+135+i*57
		if i%2==0:pill(area(x+15,v,w-30,54),Color("ebcb92"),Color.TRANSPARENT,0,5)
		tx(dim[i],area(x+23,v,gap*.207,54),20,INK,-1)
		tx("%.2f m"%shape[i],area(x+20+gap*.21,v,gap*.319,54),21,INK,1)
		tx("%s %d cm"%[where[i],floori(extra[i]*100.)],area(x+20+gap*.529,v,gap*.462,54),20,PINE,1)
	starline(x+19,x+w-19,y+320,FAINT)
	tx("旗と乗降階段は格納",area(x+20,y+333,w-40,33),19,INK,-1)
	tx("レールの高さ %.0f cm を含めて検査"%[clearance.rail*100],area(x+20,y+372,w-40,36),17,TEA,-1)
func fit_plates():
	slot()
	if clearance.is_empty():
		clearance=JSON.parse_string(FileAccess.get_file_as_string("res://minamo/terrace/berth/inspection.json"))
	if not vehicle_plates.has(layout_view):
		vehicle_plates[layout_view]=load("res://minamo/terrace/berth/%s.webp"%FIT_PARTS[layout_view])
	var w=640 if tall else 1280
	var h=1280 if tall else 720
	draw_rect(area(0,0,w,h),DEEP)
	pill(area(0,-5,w,82),INLET,BRASS,2,0)
	img("garage",Vector2(40,38),41)
	tx("ハコ舟の入庫図",area(76,10,291,54),29,LIGHT,-1,BOOK)
	if not tall:
		tx("1 〜 3　図を切り替え",area(688,10,327,54),18,FOAM,1)
	button("transfer","入庫検査",area(295,12,142,53) if tall else area(415,12,213,53),"gold","",20,"レールに沿って動かす  [Space]")
	button("back","整備に戻る",area(w-186,12,166,52),"sea","",20)
	var photo=area(14,101,612,408) if tall else area(20,93,858,572)
	pill(photo.grow(4),INLET,BRASS,2,5,3)
	draw_texture_rect(vehicle_plates[layout_view],photo,false)
	blip("plan:"+str((layout_view+1)%3),photo,"次の図",PackedVector2Array(),false)
	var yy=532 if tall else 95
	var x=14 if tall else 898
	var length=612 if tall else 362
	var each=(length-12)/3.
	for i in 3:
		button("plan:"+str(i),FIT_LABELS[i],area(x+i*(each+6.),yy,each,58),"gold" if i==layout_view else "dark","",20 if tall else 17)
	fit_chart(Vector2(x,615 if tall else 172),length)
	para(FIT_NOTE[layout_view],area(x+5,1077 if tall else 626,length-10,86),21 if tall else 18,PEARL,-1,3,27)
	tx("同じ車体を使った静止図",area(16,1199 if tall else 675,length if tall else 865,33),17,MUTED)
