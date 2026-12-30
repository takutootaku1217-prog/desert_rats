extends RefCounted
## Optional fallback for existing individual 2D cels with no bones.
## Pass a tightly sliced, straight RGBA8 image with its pivot, and a pixel pitch.
## The offline pass in tests/Catalog.gd uses the same entry point and cache.
## Top tufts and horn tips don't define shoulder height. Facing is not a clock.
static func unit_point(p:Vector2,pin:Vector2,px:float)->Array:
    var v:Vector2=((p+Vector2(.5,.5)-pin)/px).snapped(Vector2(.001,.001))
    return [v.x,v.y]

static func pupils(pixels:Dictionary,stride:int,rise:float)->Array:
    var scan:=pixels.duplicate()
    var spots:=[]
    for offset in pixels:
        if not scan.has(offset):continue
        var todo:=[offset]
        scan.erase(offset)
        var area:=0
        var center:=Vector2.ZERO
        while not todo.is_empty():
            var v:=int(todo.pop_back())
            area+=1
            center+=Vector2(v%stride,floori(v/float(stride)))
            for step in [-1,1,-stride,stride,-stride+1,-stride-1,stride+1,stride-1]:
                if scan.erase(v+step):todo.append(v+step)
        if area>=2:spots.append([area,center/area])
    spots.sort_custom(func(a,b):return a[0]>b[0])
    if spots.is_empty():return []
    var found:=[spots[0][1]]
    for j in range(1,spots.size()):
        var p:Vector2=spots[j][1]
        if absf(p.x-found[0].x)>rise*.077 and absf(p.y-found[0].y)<rise*.31:
            found.append(p)
            break
    if found.size()==1:found.append(found[0])
    return found

static func measure(im:Image,pin:Vector2,px:float=1.,face:Array=[])->Dictionary:
    assert(im.get_format()==Image.FORMAT_RGBA8 and px>0.)
    var width:=im.get_width()
    var height:=im.get_height()
    var alpha:=im.get_data()
    var rows:=[]
    var specks:Dictionary={}
    var lo:=width
    var hi:=-1
    var y0:=-1
    var y1:=-1
    var total:int=0
    var sum_x:float=0.
    var sum_y:float=0.
    for y in height:
        var a:=width
        var b:=-1
        var mass:=0
        var line:=y*width
        for x in width:
            var off:=(line+x)*4
            if alpha[off+3]<178:continue
            if x<a:a=x
            b=x
            sum_x+=x
            mass+=1
            if face.is_empty() and alpha[off]>235 and alpha[off+1]>175 and alpha[off+1]-alpha[off+2]>109:
                specks[line+x]=true
        if mass<=1:continue
        if y0==-1:y0=y
        y1=y
        total+=mass
        sum_y+=mass*y
        lo=mini(lo,a)
        hi=maxi(hi,b)
        rows.append([y,a,b,mass])
    assert(total>=24 and hi-lo>=6)
    var rise:=float(y1-y0)
    var span:=float(hi-lo)
    var core:=Vector2(sum_x/maxi(1,total),sum_y/maxi(1,total))
    var u:=clampf((sqrt(float(total))*.53+rise*.28+span*.19)/(px*59.),.58,1.63)
    var center:=unit_point(core,pin,px)
    var bright:=face if face.size()==2 else pupils(specks,width,rise)
    var eyes:=[[0.,-330.],[0.,-330.]]
    if bright.size()==2:
        eyes=[unit_point(bright[0],pin,px),unit_point(bright[1],pin,px)]
    var widest:=0.
    var roots:=[]
    # shoulder, foreleg, trunk, foot. For each row score actual unoccluded edges.
    for j in 8:
        var left:bool=(j&1)==0
        var d:int=-1 if left else 1
        var side:=1 if left else 2
        var goal:float=core.y+rise*[-.064,.146,.058,.306][j>>1]
        var best:=1.e7
        var edge:Vector2
        var inner:Vector2
        for row in rows:
            var y:int=row[0]
            var x:int=row[side]
            if absf(y-goal)*1.68>best+9.:continue
            var n:=0
            for a in range(1,ceili(8.*px*u)+1):
                var next:=x-d*a
                if next<0 or next>=width or alpha[(y*width+next)*4+3]<178:break
                n+=1
            var cost:=absf(y-goal)*1.92+absf(x-core.x)*.032
            if n<2.*px*u:cost+=7.*px
            if (x-core.x)*d<0:cost+=6.*px
            if j<=5 and int(row[3])<span*.38:cost+=8.*px
            for q in bright:
                var diff:=Vector2(x,y)-Vector2(q)
                cost+=maxf(0.,u*7.6*px-diff.length())*1.99
            if cost<best:
                best=cost
                edge=Vector2(x,y)
                inner=Vector2(x-d*minf(n,roundf(5.4*u*px)),y)
        var a:=unit_point(edge,pin,px)
        var b:=unit_point(inner,pin,px)
        var ahead:=snappedf((edge.y-goal+rise*.02)/px,.001)
        roots.append(a+b+[ahead]+b)
        if not left and j<=5:widest=maxf(widest,(roots[j][0]-roots[j-1][0])*.5)
    var bar:=Vector2((roots[4][0]+roots[5][0])*.5,(roots[4][1]+roots[5][1])*.5)
    var waist:=clampf(widest*.76,12.*u,25.6*u)
    var low:=unit_point(Vector2(lo,y0),pin,px)
    var high:=unit_point(Vector2(hi,y1),pin,px)
    var face_y:float=center[1]-.12*rise/px
    var base:=[roots[6].slice(2,4),roots[7].slice(2,4)]
    return {"root":roots,"bbox":low+high,"belt":[bar.x,bar.y],"waist":snappedf(waist,.001),
        "crest":snappedf((roots[1][1]+roots[0][1])*.5-low[1],.001),"eyes":eyes,
        "unit":snappedf(u,.001),"feet":base,"toes":base,"body":center,
        "neck":[center[0],snappedf(face_y,.001)],"pate":eyes[0],"tip":[]}
