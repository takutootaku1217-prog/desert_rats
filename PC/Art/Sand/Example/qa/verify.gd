extends SceneTree
## Offline resource, indexing, timeline and input checks. No save UI.
const Book=preload("res://dunes/aogami/book.gd")
const Scene=preload("res://dunes/aogami/Room.tscn")
var count=0
var errors=0
func check(ok:bool,note:String):
	count+=1
	if not ok:
		if errors<10:push_error(note)
		errors+=1

func _initialize():
	go.call_deferred()

func go():
	var g=Scene.instantiate()
	g.frozen=true
	root.add_child(g)
	var b=g.book
	check(b.count==520 and b.has_atlas and b.errors.is_empty(),"archive header")
	if errors>0:quit(1);return
	var low=0
	var pictures=0
	for m in 5:
		for d in (1 if m==4 else 8):
			for n in Book.CELL_COUNT[m]:
				var tag=str([m,d,n])
				for sun in [false,true]:
					if m<4:
						var tex=b.socket(0,m,d,n,sun)[0]
						var side=192 if sun else 164
						check(tex!=null and tex.get_size()==Vector2(side,side),"Missing 1x "+tag)
						if not sun:low+=1
					if not sun or m in [0,4]:
						var tex=b.hi(0,m,d,n,sun)
						var side=896 if m==0 else (192 if sun else (640 if m==4 else 512))
						check(tex!=null and tex.get_size()==Vector2(side,side),"Missing HD "+tag)
						pictures+=1
			check(b.pairs.size()<=b.KEEP_NATIVE and b.high_bytes<=b.KEEP_MEMORY and b.textures.size()<=b.KEEP_HD,"texture budget")
		b.prune(0,0)
		check(b.used==0 and b.high_bytes==0,"book cleanup")
	check(b.errors.is_empty() and low==520 and pictures==720,"all frames")
	for m in 4:
		for j in Book.CELL_COUNT[m]:
			var atlas=b.stripe(m,j)
			check(atlas!=null and atlas.get_size()==Vector2(1888,236),"eight views "+str([m,j]))
		check(b.row_cache.size()==Book.CELL_COUNT[m],"per-clip strip count")
	b.reset_view()
	check(b.row_cache.is_empty(),"release strips")
	print("Pairs ",low,"  HD ",pictures,"  strips 65")
	var ids=["pose","idle","walk","scent","turn"]
	var all_samples=0
	for m in 5:
		g.operate(ids[m])
		for n in Book.CELL_COUNT[m]:
			g.seconds=float(n*g.cell_ticks(m))/g.CLOCK
			g.sample()
			check(g.frame==n and g.method()==m,"sample "+str([m,n]))
			if m<4:check(g.shots.size()==2 and g.shots[0].n==g.shots[1].n and g.shots[1].width==164,"two scales")
			else:check(g.shots.size()==1 and g.shots[0].d==floori((n+6)/12.)%8,"turn index")
			all_samples+=1
	g.operate("grid")
	for m in 4:
		g.operate(ids[m])
		check(g.shots.size()==8,"grid")
		for d in 8:
			var a=g.shots[d]
			check(a.hd and a.d==d and a.m==m and g.folio.area(d).has_point(a.p),"grid anchor")
	g.operate("scale")
	for a in g.shots:check(not a.hd and a.width==164,"1x grid")
	g.operate("cell5")
	check(g.where==g.CLOSE and g.direction==5,"grid opens chosen orientation")
	g.operate("field")
	g.operate("walk")
	var furthest=0.
	for k in 3:
		g.operate("map")
		for d in 8:
			g.operate("dir"+str(d))
			var last:Vector2=g.shots[0].p
			for i in range(1,277):
				g.seconds=i*.065
				g.sample()
				var a=g.shots[0]
				var delta=last.distance_to(a.p)
				furthest=maxf(furthest,delta)
				check(delta<4.5 and Rect2(96,175,1088,351).has_point(a.p),"world step "+str([k,d,i,delta,a.p]))
				last=a.p
	g.operate("close")
	g.operate("scent")
	g.operate("prev")
	check(g.frozen and g.frame==31,"wrap backwards")
	g.operate("next")
	check(g.frozen and g.frame==0,"wrap forwards")
	g.operate("turn")
	g.frozen=true
	g.seconds=95./24.
	g.operate("next")
	check(g.frame==0,"turn loop")
	g.operate("prev")
	check(g.frame==95,"turn reverse")
	g.operate("play")
	for i in 136:
		var before=g.frame
		g._process(.079 if i%5==0 else .021)
		check(posmod(g.frame-before,96)<=1,"turn skips a heading")
	g.operate("back")
	check(g.where==g.CLOSE,"turn return")
	for name in ["dust","shade","slow","clean"]:
		var was=g.get(name)
		g.operate(name)
		check(g.get(name)!=was,name)
		g.operate(name)
		check(g.get(name)==was,name)
	g.operate("grid")
	for m in [1,2,3]:
		g.operate(ids[m])
		for i in 64:
			var before=g.frame
			g._process(.20 if i%8==0 else .018)
			check(posmod(g.frame-before,Book.CELL_COUNT[m])<=1,"skip after slow redraw")
	g.operate("idle")
	g.operate("play")
	var prev=g.seconds
	g._process(1.0)
	check(g.seconds==prev,"pause")
	g.operate("play")
	g._process(.16)
	check(g.frame==1,"resume")
	print("Timeline ",all_samples,"  max 65 ms travel in screen pixels ",furthest)
	g.free()
	print("AOGAMI_VERIFY checks=",count," failed=",errors)
	quit(0 if errors==0 else 1)
