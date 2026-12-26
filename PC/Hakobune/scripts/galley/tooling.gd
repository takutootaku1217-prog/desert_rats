extends RefCounted
## Shared fittings, snapped to the workshop's 256 x 112 art coordinates.
const DARK := Color("351d22")
const STEEL := Color("586671")
const TRIM := Color("abb6aa")
const BRASS := Color("d88335")
const LIGHT := Color("ffcd69")
const HOT := Color("fa7538")

static func box(c: CanvasItem, area: Rect2, x:int,y:int,w:int,h:int,col:Color) -> void:
	var start:Vector2=(area.position+area.size*Vector2(x,y)/Vector2(256,112)).round()
	var end:Vector2=(area.position+area.size*Vector2(x+w,y+h)/Vector2(256,112)).round()
	c.draw_rect(Rect2(start,end-start),col)

static func paint(c:CanvasItem,area:Rect2,bench:int,furnace:int)->void:
	if bench>=2:
		# Bolted edge, two steel jaws and the screw of a bench vise.
		box(c,area,48,87,52,4,DARK)
		box(c,area,48,87,51,2,STEEL)
		for x in [51,61,85,96]:box(c,area,x,87,2,1,LIGHT)
		box(c,area,57,77,15,9,DARK)
		box(c,area,58,78,13,6,STEEL)
		box(c,area,58,77,6,2,TRIM)
		box(c,area,67,77,5,2,TRIM)
		box(c,area,55,82,9,2,BRASS)
		box(c,area,55,80,1,6,LIGHT)
		box(c,area,90,91,4,17,STEEL)
		box(c,area,90,92,1,14,TRIM)
	if bench>=3:
		box(c,area,75,59,6,27,DARK)
		box(c,area,76,59,3,26,STEEL)
		box(c,area,75,58,22,7,DARK)
		box(c,area,76,59,20,3,BRASS)
		box(c,area,77,59,18,1,LIGHT)
		box(c,area,88,65,6,10,STEEL)
		box(c,area,89,65,2,10,TRIM)
		box(c,area,85,75,11,3,DARK)
		box(c,area,86,75,9,2,BRASS)
	if furnace>=2:
		box(c,area,180,30,13,7,DARK)
		box(c,area,179,31,6,59,DARK)
		box(c,area,180,31,4,57,BRASS)
		box(c,area,180,32,12,3,BRASS)
		box(c,area,181,31,12,1,LIGHT)
		box(c,area,181,32,1,54,LIGHT)
		for y in [38,74,85]:
			box(c,area,178,y,8,4,DARK)
			box(c,area,179,y,6,2,TRIM)
		box(c,area,176,50,13,13,DARK)
		box(c,area,177,51,11,11,BRASS)
		box(c,area,178,52,9,8,Color("f5db9a"))
		for i in 4:box(c,area,181+i,57-i,2,1,DARK)
	if furnace>=3:
		box(c,area,209,3,37,8,DARK)
		for x in [210,220,230,240]:
			box(c,area,x,5,5,20,STEEL)
			box(c,area,x,5,1,20,TRIM)
		box(c,area,203,14,46,7,DARK)
		box(c,area,204,15,44,4,BRASS)
		box(c,area,204,15,44,1,LIGHT)
		for x in [196,205,214,223,232,241]:
			box(c,area,x,39,6,4,DARK)
			box(c,area,x,40,5,2,HOT)
