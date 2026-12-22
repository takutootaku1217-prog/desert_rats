extends "res://minamo/ui/berth.gd"
## Stand-alone workshop inspection. The previous plate and the actual square
## are never altered. One rail coordinate drives geometry, shade and distance.
const InspectionStage=preload("res://minamo/terrace/trolley.gd")
var running:=false
var inspection:=0.
var cutaway:=false
var trolley
var shuttle_rect:=Rect2()
var inspection_speed:=0.
var outbound:=false
func open_rails():
	running=false;outbound=false
	inspection=0.;inspection_speed=0.
	cutaway=layout_view==1
	if trolley==null:
		trolley=InspectionStage.new()
		add_child(trolley)
func leave_rails():
	running=false
	if trolley!=null:
		trolley.hide()
		trolley.queue_free()
		trolley=null
func scrub_to(f:float):
	inspection=clampf(f,0.,1.)
	inspection_speed=.0
	running=false
	if inspection==1.:outbound=true
	elif inspection==.0:outbound=false
	if trolley:trolley.slide(inspection)
	queue_redraw()
func scrub_screen(x:float):
	scrub_to((x-shuttle_rect.position.x-15.)/(shuttle_rect.size.x-30.))
func change_motion():
	inspection_speed=0.
	running=not running
	if inspection>=1.:outbound=true
	if inspection<=0.:outbound=false
	queue_redraw()
func travel_by(dt:float):
	if not running:return
	var remaining=inspection if outbound else 1.-inspection
	# Accelerate with the load. A finite braking distance brings the
	# carriage gently to the selected endpoint in either direction.
	var step=minf(.1,dt)
	var v=minf(.168,sqrt(maxf(.0,2.*.165*remaining)))
	inspection_speed=move_toward(inspection_speed,v,.165*step)
	var d=step*inspection_speed
	if remaining<=maxf(.00006,d):scrub_to(0. if outbound else 1.)
	else:
		inspection+=d*(-1. if outbound else 1.)
		trolley.slide(inspection)
func inspection_page():
	slot()
	var sw=640 if tall else 1280
	var sh=1280 if tall else 720
	draw_rect(area(0,0,sw,sh),DEEP)
	pill(area(0,-5,sw,82),INLET,BRASS,2,0)
	img("cabin",Vector2(41,38),44)
	tx("レール入庫検査",area(77,5,340,64),30,PEARL,-1,BOOK)
	button("back","入庫図に戻る",area(sw-208,12,190,53),"sea","",19)
	if not tall:tx("Space  再生・停止　　← →  微調整　　X  屋根",area(335,10,697,53),18,FOAM,1)
	var photo=area(14,103,612,408) if tall else area(18,95,897,598)
	pill(photo.grow(5),INLET,BRASS,2,5,3)
	trolley.show_in(photo)
	trolley.roof(not cutaway)
	trolley.slide(inspection)
	blip("traverse",photo,"",PackedVector2Array(),false)
	var w=612 if tall else 328
	var x=14 if tall else 934
	var y=533 if tall else 95
	var inner=w-34
	paper(area(x,y,w,596))
	tx("停止位置まで",area(x+18,y+12,inner,42),23,INK,-1,BOOK)
	var distance=(1.-inspection)*InspectionStage.REACH
	tx("%.2f m"%distance,area(x+10,y+57,w-20,71),46,TEA,0,BOOK)
	tx("進入路",area(x+18,y+139,inner*.5,29),17,TEA,-1)
	tx("庫内",area(x+w-18-inner*.5,y+139,inner*.5,29),17,TEA,1)
	shuttle_rect=area(x+15,y+165,w-30,56)
	var end=shuttle_rect.end.x-15.
	var start=shuttle_rect.position.x+15.
	var at=lerpf(start,end,inspection)
	var mid=shuttle_rect.get_center().y
	pill(area(start-3,mid-4,end-start+6,8),TEA,TEA,0,4)
	pill(area(start-3,mid-4,at-start+6,8),SEA,SEA,0,4)
	for n in 5:
		dot(lerpf(start,end,n*.25),mid,5.,HONEY)
	dot(at,mid,15.,INK)
	dot(at,mid,12.,HONEY)
	dot(at,mid,6.,SEA)
	blip("railbar",shuttle_rect,"",PackedVector2Array(),false)
	for i in 3:
		var width=(inner-12.)/3.
		var f=absf(inspection-.5*i)<.00001
		button("travel:"+str(i*50),["手前","中間","奥"][i],area(x+17+(width+6)*i,y+231,width,53),"sea" if f else "dark","",19)
	var title="停止" if running else ("台車を戻す" if outbound else "奥まで引き込む")
	button("traverse",title,area(x+17,y+300,inner,58),"gold","",21)
	button("cutaway","屋根を戻す" if cutaway else "屋根と手前の壁を外す",area(x+17,y+368,inner,57),"sea" if cutaway else "dark","",19)
	starline(x+17,x+w-17,y+448,FAINT)
	tx("仮設レール  15.38 m",area(x+17,y+457,inner,42),19,INK,0,BOOK)
	tx("階段と旗を格納した標準車体を",area(x+15,y+505,w-30,35),17,TEA)
	tx("台車に固定して動かす検査です",area(x+15,y+540,w-30,35),17,TEA)
	if tall:
		tx("車体をタップすると再生・停止できます",area(18,1143,604,47),21,PEARL)
		tx("つまみで位置を調整できます",area(18,1192,604,43),20,MUTED)
