extends Node2D
## Display-only HP sample. One bar and optional colour-independent status shapes.
## The HP fraction is fixed by the test case. No hit point simulation.
const S=preload("res://tide/Status.gd")
var flags:=-1
var fraction:=.77
var symbols:=true
var small:=false
const INKS:=[Color("ff7859"),Color("4acbff"),Color("df9fff"),Color("62f2a1")]
const BASE:=Color("0b1927")
func refresh(mask:int,size:float,markers:bool)->void:
    var unit:=size<1.35
    if flags==mask and small==unit and symbols==markers:return
    flags=mask
    symbols=markers
    small=unit
    queue_redraw()
func _draw()->void:
    var k:=1.31 if small else 1.
    draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*k)
    var w:=54.
    var y:=-6.5
    draw_rect(Rect2(-w*.5-1.,y-1.,w+2.,8.),Color(.02,.05,.09,.7))
    draw_rect(Rect2(-w*.5,y,w,6.),Color(.55,.67,.61,.96))
    draw_rect(Rect2(-w*.5+.64,y+.65,w-1.28,4.7),BASE)
    draw_rect(Rect2(-w*.5+1.43,y+1.43,(w-2.86)*fraction,3.12),Color("7ddeb0"))
    draw_rect(Rect2(-w*.5+1.43,y+1.43,(w-2.86)*fraction,.91),Color("d9ffd1"))
    if not symbols or not flags:return
    var needles:=[bool(flags&S.ATTACK),bool(flags&S.GUARD),bool(flags&S.SPECIAL),bool(flags&(S.HEAL|S.HOT))]
    var j:=0
    var count:=needles.count(true)
    for i in 4:
        if not needles[i]:continue
        var c:=Vector2((j-(count-1)*.5)*12.7,-14.05)
        draw_set_transform(c*k,0.,Vector2.ONE*k)
        draw_rect(Rect2(-5.99,-5.98,12.,12.),Color(.035,.074,.14,.92))
        var ink:Color=INKS[i]
        match i:
            0:
                for s in [0.,3.85]:
                    draw_polyline(PackedVector2Array([Vector2(-3.95,-.76+s),Vector2(0,-3.51+s),Vector2(3.9,-.76+s)]),ink,1.96,true)
            1:
                draw_colored_polygon(PackedVector2Array([Vector2(-4,-2.75),Vector2(0,-4.58),Vector2(4,-2.75),Vector2(3.4,1.8),Vector2(0,4.62),Vector2(-3.4,1.8)]),ink)
                draw_polyline(PackedVector2Array([Vector2(-.66,-2.32),Vector2(.33,-2.67),Vector2(.21,2.19)]),BASE,1.51,true)
            2:
                draw_colored_polygon(PackedVector2Array([Vector2(0,-5.12),Vector2(1.46,-1.18),Vector2(5.03,.17),Vector2(1.6,1.23),Vector2(-.32,5.1),Vector2(-1.77,1.64),Vector2(-5.11,-.15),Vector2(-1.53,-1.34)]),ink)
            3:
                draw_circle(Vector2(0,.81),3.61,ink,true,-1,true)
                draw_colored_polygon(PackedVector2Array([Vector2(0,-4.9),Vector2(3.27,-.53),Vector2(-3.27,-.53)]),ink)
                draw_circle(Vector2(.9,1.41),1.06,BASE)
        j+=1
