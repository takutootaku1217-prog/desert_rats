extends "res://minamo/ui/album.gd"
## Survey book: north-up plan traced from the same meshes, doors and path cells.
## Opening it just holds the current walk. Only the two action buttons commit.
const SURVEY_SHEET=preload("res://minamo/terrace/courts.webp")
const JOURNEYS=["mill","market","inn","garage","glass","cabin"]
const VIA_LABEL={"step":"石段","ramp":"坂道","bridge":"水門橋","pier":"桟橋"}
const BLUE_DOT=Color("197987")
const WHITE_DOT=Color("fff6cd")
const DIRECT=Color("af3c1a")
# A landscape stop is never a facility. An unlabelled ground pin can
# also be selected on the projected top plan at the current walk grid.
const SPOTS={
	"rail":["水門橋","欄干と水鏡","eye",Vector2(.54,21.31),5,2],
	"lane":["商店の裏路地","屋根を透かす  X","market",Vector2(-25.125,-11.125),3,1],
	"wheel":["水車の裏","羽根を透かす  X","mill",Vector2(-2.40,-14.10),5,2],
	"pier":["宿の桟橋","モモと水辺の席","inn",Vector2(11.018,.224),5,1],
	"fruit":["果樹の丘","石段の上から","glass",Vector2(16.55,-13.26),2,1],
	"south":["南門の坂道","車輪の跡と車庫","garage",Vector2(16.285,29.64),0,1]}
var marked_point=Vector2.ZERO
var last_stroll="rail"
var last_door="mill"
var route_id="mill"
var route_nodes=PackedVector2Array()
var route_stats={}
var route_open=false
var route_until:=0.

func scenic()->bool:return route_id not in JOURNEYS
func stops_on_page()->Array:return SPOTS.keys() if scenic() else JOURNEYS
func spot_name(key:String)->String:
	if key in SPOTS:return SPOTS[key][0]
	return "目印" if key=="marked" else PLACARD.get(key,"")
func plot_route(dest:String):
	if dest not in JOURNEYS and dest not in SPOTS and dest!="marked":return
	var n=street.nav
	var finish=marked_point if dest=="marked" else (SPOTS[dest][3] if dest in SPOTS else n.door(dest))
	if not n.open(finish):return
	route_id=dest
	if dest in SPOTS:last_stroll=dest
	elif dest in JOURNEYS:last_door=dest
	route_nodes=PackedVector2Array([street.hero.pos])
	route_nodes.append_array(n.route(street.hero.pos,finish))
	var distance=0.
	var profile=PackedVector2Array([Vector2(0,n.altitude(street.hero.pos))])
	var via=PackedStringArray()
	var route_details=[]
	var last=""
	for j in range(1,route_nodes.size()):
		var p=route_nodes[j-1]
		var q=route_nodes[j]
		var d=p.distance_to(q)
		var count=maxi(1,ceili(d/.138))
		for i in range(1,count+1):
			var t=float(i)/count
			var at=p.lerp(q,t)
			var k=n.kind(at)
			if VIA_LABEL.has(k) and k!=last:
				route_details.append([k,distance+t*d])
				if not k in via:via.append(k)
			last=k
			profile.append(Vector2(distance+t*d,n.altitude(at)))
		distance+=d
	route_stats={"distance":distance,"via":via,"profile":profile,"events":route_details,"finish":finish}
	route_open=route_nodes.size()>=2 or street.hero.pos.distance_to(finish)<.015
	queue_redraw()

func map_sheet()->Rect2:
	return area(14,86,612,544) if tall else area(19,71,702,624)
func surface(u:Vector2)->Vector2:
	var sheet=map_sheet()
	return sheet.get_center()+u*(sheet.size.x/72.)
func pin(tag:String)->Vector2:
	if tag in SPOTS:return surface(SPOTS[tag][3])
	var a=street.nav.data.where[tag].p
	return surface(Vector2(a[0],a[1]))
func map_route():
	var bounds=map_sheet()
	board(bounds.grow(6),TEA,HONEY,11)
	draw_texture_rect(SURVEY_SHEET,bounds,false)
	blip("mapmark",bounds,"",PackedVector2Array(),false)
	var edge=bounds.get_center()
	var top=bounds.position+Vector2(37,36)
	pill(area(top.x-21,top.y-25,42,70),Color("102c34dc"),BRASS,1,9)
	tx("北",area(top.x-19,top.y-24,38,29),18,PEARL)
	var arrow=PackedVector2Array([top+Vector2(0,6),top+Vector2(-12,36),top+Vector2(0,29),top+Vector2(12,36)])
	draw_colored_polygon(arrow,HONEY)
	var pen=bounds.position+Vector2(bounds.size.x*.774,23.)
	var length_px=bounds.size.x*10/72.
	for d in range(2):
		draw_rect(area(pen.x+length_px*.5*d,pen.y,length_px*.5,6.),INK if d==0 else PAPER)
	draw_rect(area(pen.x,pen.y,length_px,6.),INK,false,1.)
	tx("10 m",area(pen.x+length_px*.5-35,pen.y+7,70,25),16,LIGHT,0,GOTHIC,true)
	for place in stops_on_page():
		var p=pin(place)
		var id="route:"+place
		var picked=place==route_id
		var ring=27. if picked else 21.
		dot(p.x,p.y+3.,ring+1.,Color(0.,.0,.0,.39))
		dot(p.x,p.y,ring+1.3,INK)
		dot(p.x,p.y,ring,HONEY if picked or over(id) else BRASS)
		dot(p.x,p.y,ring-3.,DIRECT if picked else (PINE if over(id) else INLET))
		if scenic():tx(str(SPOTS.keys().find(place)+1),area(p.x-ring,p.y-ring,ring*2,ring*2),22,PEARL)
		else:img(place,p,ring*1.41)
		blip(id,area(p.x-31,p.y-31,62,62),"",PackedVector2Array(),false)
	# A route goes all the way to the sill, never through the roof icon.
	var path=PackedVector2Array()
	for xy in route_nodes:path.append(surface(xy))
	if route_open and route_stats.distance>.036:
		draw_polyline(path,Color("623c2c"),9.,true)
		draw_polyline(path,WHITE_DOT,6.8,true)
		draw_polyline(path,BLUE_DOT,3.6,true)
		var tick=15.
		for i in range(1,path.size()):
			var a=path[i-1]
			var b=path[i]
			var d=a.distance_to(b)
			while tick<=d:
				var q=a.move_toward(b,tick)
				dot(q.x,q.y,2.22,WHITE_DOT)
				tick+=15.
			tick-=d
		var goal=path[-1]
		if scenic():
			var point_id=SPOTS.keys().find(route_id)+1
			if point_id>0:
				var r=25.
				dot(goal.x,goal.y,r,INK)
				dot(goal.x,goal.y,r-1.5,HONEY)
				dot(goal.x,goal.y,r-4.,DIRECT)
				tx(str(point_id),area(goal.x-r,goal.y-r,2*r,2*r),24,PEARL)
		if not scenic() or route_id=="marked":
			dot(goal.x,goal.y,10,INK)
			dot(goal.x,goal.y,8,WHITE_DOT)
			dot(goal.x,goal.y,6,DIRECT)
	var origin_pt=path[0]
	dot(origin_pt.x,origin_pt.y,11.,INK)
	dot(origin_pt.x,origin_pt.y,9.,WHITE_DOT)
	dot(origin_pt.x,origin_pt.y,6.15,BLUE_DOT)
	draw_arc(origin_pt,14.,0,TAU,32,Color("0c5d69"),2.,true)

func profile_chart(box:Rect2):
	# Common vertical scale (−0.72 m to +3.96 m) for every trip.
	pill(box,Color("e7cd94"),Color("ac8149"),1,5)
	var base=box.position+Vector2(13,box.size.y-14.)
	var amount=box.size.x-26.
	var h=box.size.y-24.
	var reference=base.y-.72*h/4.68
	draw_line(Vector2(base.x,reference),Vector2(base.x+amount,reference),Color("bf9d5c"),1.5,true)
	if route_stats.distance<=.04:
		tx("この場所にいます" if scenic() else "入口に着いています",box,20,INK)
		return
	var way=PackedVector2Array()
	var den=maxf(.04,route_stats.distance)
	for p in route_stats.profile:
		way.append(base+Vector2((p.x/den)*amount,-((p.y+.72)/4.68)*h))
	var line=way.duplicate()
	line.append(Vector2(base.x+amount,box.end.y-4.))
	line.append(Vector2(base.x,box.end.y-4.))
	draw_colored_polygon(line,Color("afba82"))
	draw_polyline(way,PINE,3.,true)
	for i in [0,-1]:
		dot(way[i].x,way[i].y,6.,WHITE_DOT)
		dot(way[i].x,way[i].y,4.5,BLUE_DOT if i==0 else DIRECT)
func route_panel(r:Rect2):
	var x=r.position.x
	var y=r.position.y
	var w=r.size.x
	var gap=10.
	var bw=(w-gap)*.5
	var walks=scenic()
	button("services","施設",area(x,y-1,131,44),"gold" if not walks else "dark","market",19)
	button("sights","散策",area(x+141,y-1,131,44),"gold" if walks else "dark","eye",19)
	tx("切替 Q　　←  →",area(x+276,y,w-279,41),18,HONEY,1)
	for j in 6:
		var place=stops_on_page()[j]
		var id="route:"+place
		var p=area(x+(j%2)*(bw+gap),y+51+int(j/2)*82,bw,73)
		var selected=route_id==place
		board(p,VELVET if selected else (PINE if over(id) else INLET),HONEY if selected or over(id) else BRASS,8)
		if walks:
			var centre=p.position+Vector2(36,36)
			dot(centre.x,centre.y,22.,HONEY)
			dot(centre.x,centre.y,19.,DIRECT if selected else PINE)
			tx(str(j+1),area(centre.x-19,centre.y-19,38,38),21,PEARL)
		else:img(place,p.position+Vector2(37,36),45)
		tx(spot_name(place),area(p.position.x+70,p.position.y+6,bw-87,33),23,LIGHT,-1,BOOK)
		tx(SPOTS[place][1].trim_suffix("  X") if tall and walks else (SPOTS[place][1] if walks else SECOND[place]),area(p.position.x+70,p.position.y+39,bw-83,29),17,HONEY,-1)
		if selected:jewel(p.end.x-19,p.position.y+20,6,HONEY)
		blip(id,p)
	var j0=y+305
	var card=area(x,j0,w,r.size.y-391)
	paper(card)
	var from_z=route_stats.profile[0].y
	var to_z=route_stats.profile[-1].y
	tx(("目印まで　" if walks else "入口まで　")+"%.1f m"%route_stats.distance,area(x+22,j0+13,w*.64,42),24,INK,-1,BOOK)
	tx("地面の高さ",area(x+w-187,j0+16,164,36),18,TEA,1)
	var stops=[]
	for k in route_stats.via:stops.append(VIA_LABEL[k])
	var guide="　→　".join(stops)
	if stops.is_empty():guide="段差のない道"
	if route_stats.distance<.05:guide="到着"
	tx(guide,area(x+22,j0+58,w-44,39),19,TEA,-1)
	var graph=area(x+22,j0+106,w-44,card.size.y-166.)
	profile_chart(graph)
	var bottom=card.end.y-52.
	dot(x+33,bottom+18,6.5,BLUE_DOT)
	tx("現在地  %.2f m"%from_z,area(x+49,bottom,w*.48,36),18,INK,-1)
	var end_text=("目印  " if walks else "入口  ")+"%.2f m"%to_z
	dot(x+w-47-tw(end_text,18),bottom+18,6.5,DIRECT)
	tx(end_text,area(x+w*.49,bottom,w*.51-28,36),18,INK,1)
	if route_open:
		button("routewalk","歩いて行く",area(x,r.end.y-68,bw,66),"sea","",25)
	if walks:
		button("routefast","すぐ行く",area(x+bw+gap,r.end.y-68,bw,66),"gold","eye",25,"指定した場所へ直接移動  E")
	else:
		button("routefast","すぐ入る",area(x+bw+gap,r.end.y-68,bw,66),"gold",route_id,25)

func show_paths():
	draw_rect(area(0,0,640,1280) if tall else area(0,0,1280,720),DEEP)
	img("map",Vector2(45,35),42)
	tx("街の道順",area(81,6,231,55),29,PEARL,-1,BOOK)
	if tall:
		tx("道に目印を置く",area(263,6,211,55),20,HONEY)
		button("close","戻る",area(480,10,140,54),"dark","",23)
	else:
		tx("地図の道を押して目印を置く　／　移動は下のボタンで決定",area(271,9,761,46),20,HONEY,-1)
		button("close","戻る    G",area(1110,9,150,49),"dark","",19)
	map_route()
	route_panel(area(16,648,608,606) if tall else area(747,72,512,619))
