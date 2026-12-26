#!/usr/bin/env python3
"""Compile the illustrated field notes from the unedited captures and measurements.
python Studio/book.py /tmp/Review.pdf
Needs PyMuPDF, fonttools, Noto CJK (JP face number 0 in the TTCs).
Images are embedded as images. The chart data, type and links remain vector.
"""
import argparse, csv, gzip, json, math, os, re, subprocess, tempfile
from pathlib import Path
from statistics import mean
import fitz
folder=Path(__file__).resolve().parents[1]
media=folder/'Media'
qa=folder/'Checks'
paper='fbf1df'
blush='f0dec4'
cream='fff9ef'
gold='f9c477'
plum='271629'
aub='3d2340'
purple='683967'
violet='90599d'
warm='af572e'
sea='167568'
mist='80e1c5'
dul='775c61'
dim='c6a8b6'
border='dbc3ad'
soft='583953'
W,H=960,1260
def c(hexcolor):
    return tuple(int(hexcolor[i:i+2],16)/255. for i in (0,2,4))
def read(path):
    op=gzip.open if path.name.endswith('.gz') else open
    with op(path,'rt',encoding='utf8') as f:return list(csv.DictReader(f))
def load(p):return json.loads(p.read_text())
def nice(v,n=1):return f'{float(v):,.{n}f}'
def fmt(val):return ('%.2f'%float(val)).rstrip('0').rstrip('.')
def require(q,detail):
    if not q:raise RuntimeError(detail)
def base(version,view=False):
    target='https://github.com/takutootaku1217-prog/desert_rats/tree/' if view else 'https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/'
    return target+version+'/PC/Art/Kemuri2/'
def fonts(temp):
    here=Path(temp)
    text=set(Path(__file__).read_text())
    text.update(''.join(chr(i) for i in range(32,127)))
    for path in [qa/'Performance/Cost.csv',qa/'Screens/Cost.csv',qa/'Performance/S1/Machine.json']:
        text.update(path.read_text())
    chars=here/'chars.txt'
    chars.write_text(''.join(sorted(text)),encoding='utf-8')
    out={}
    location=Path(os.environ.get('NOTO','/usr/share/fonts/opentype/noto'))
    for name,basefont in [('Yu','SansCJK-Regular'),('Futo','SansCJK-Bold'),('Sho','SerifCJK-Bold')]:
        file=here/(name+'.otf')
        subprocess.run(['pyftsubset',str(location/f'Noto{basefont}.ttc'),'--font-number=0','--text-file='+str(chars),'--no-hinting','--output-file='+str(file)],check=True)
        out[name]=fitz.Font(fontfile=str(file)),file
    return out
def rect(x,y,w,h,fill,line=None,width=1):
    page.draw_rect((x,y,x+w,y+h),color=c(line) if line else None,fill=c(fill) if fill else None,width=width)
def ln(x,y,x2,y2,col,w=1):
    page.draw_line((x,y),(x2,y2),color=c(col),width=w)
def dot(x,y,r,col):page.draw_circle((x,y),r,color=None,fill=c(col))
def write(x,y,s,size,col=None,b='Yu',align='l',cap=None):
    if not col:col=ink
    text=str(s)
    font=face[b][0]
    for a in text:
        require(a==' ' or font.has_glyph(ord(a)),(a,text))
    width=font.text_length(text,fontsize=size)
    if cap and width>cap:
        ratio=cap/width
        require(ratio>.76,('too wide',round(width),cap,text))
        size*=ratio;width=cap
    if align=='c':x-=width/2
    if align=='r':x-=width
    require(x>=18 and x+width<W-18 and y<=H-15,(x,width,y,s))
    page.insert_text((x,y),text,fontsize=size,fontname=b,color=c(col))
def link(x,y,w,h,url):
    if not url:
        return
    if url.startswith(tree) and (folder/url[len(tree):]).is_file():
        url=url.replace('/tree/','/blob/',1)
    page.insert_link({"kind":fitz.LINK_URI, "from":fitz.Rect(x,y,x+w,y+h), "uri":url})
def chapter(no,name,black=False):
    global page,ink,sub,accent,shade,edge,bg
    page=doc.new_page(width=W,height=H)
    for n,(_,file) in face.items():page.insert_font(fontname=n,fontfile=str(file))
    ink,sub,accent,shade,edge,bg=(cream,dim,gold,aub,soft,plum) if black else (plum,dul,warm,cream,border,paper)
    rect(0,0,W,H,bg)
    # A single curving wisp in the running header.
    path=[]
    for n in range(101):
        a=n*.102;r=1+n*.135
        path.append((68+r*math.cos(a),47+r*math.sin(a)))
    page.draw_polyline(path,color=c(accent),width=2.25)
    write(97,54,'ハコ舟    /    生物図鑑   31',20,ink,'Sho')
    write(904,54,name,17,sub,'Futo','r')
    ln(56,81,904,81,edge,1.3)
    ln(56,1187,904,1187,edge,1.3)
    write(56,1223,'KEMURIURO     /     FLOW  02',15,sub,'Futo')
    for i in range(9):
        rect(384+22*i,1213,17,5,accent if i==no-1 else edge)
    write(904,1223,f'{no:02}    /    09',17,ink,'Futo','r')
def title(text,subtitle):
    write(56,155,text,46,ink,'Sho',cap=848)
    write(57,203,subtitle,21,sub,cap=848)
def shot(name,x,y,w,h,href=None):
    path=media/name
    rect(x-2,y-2,w+4,h+4,edge)
    page.insert_image((x,y,x+w,y+h),filename=str(path),keep_proportion=True)
    if href:link(x,y,w,h,href)
def button(x,y,w,name,url,bright=False):
    hh=61
    fill=(gold if bg==plum else plum) if bright else shade
    col=(plum if bg==plum else cream) if bright else ink
    rect(x,y,w,hh,fill,fill if bright else edge,1.2)
    write(x+19,y+38,name,20,col,'Futo',cap=w-65)
    write(x+w-20,y+39,'↗',23,col,'Futo','r')
    link(x,y,w,hh,url)
def note(x,y,w,text):
    write(x,y,text,17,sub,cap=w)
def unit(n,y,headline,body):
    write(57,y,n,19,accent,'Futo')
    write(121,y,headline,23,ink,'Futo',cap=180)
    write(326,y,body,21,ink,cap=577)
def films(name):
    return raw+'Media/'+name+'.mp4'
def row(y,labels,at,sizes=None,strong=False,sketch=False,hi=None,font=19):
    if sketch:rect(56,y-28,848,41,shade)
    for i,(label,x) in enumerate(zip(labels,at)):
        write(x,y,label,font,accent if hi==i else (ink if strong else sub),
              'Futo' if strong or hi==i else 'Yu','l' if i==0 else 'r',sizes[i] if sizes else None)
def read_metrics():
    global cost,views,swaps,dating,outlines,arcs,directions,actual,notes,angle
    cost={(r['method'],r['action'],int(r['count']),float(r['zoom'])):r for r in read(qa/'Performance/Cost.csv')}
    views={(r['method'],round(160*float(r['zoom']))):r for r in read(qa/'Screens/Cost.csv')}
    swaps=read(qa/'Compass/Compass.csv')
    dating=read(qa/'Compass/SW/Overlap.csv.gz')
    outlines={k:read(qa/f'Evidence/{k}.csv') for k in ['idle','tiny','effects_ab','effects_old']}
    angle=load(qa/'Films.json')
    arcs=load(qa/'Compass/SW/Arcs.json')
    directions='N NE E SE S SW W NW'.split()
    actual=load(qa/'Replay.json')['play']
    notes=load(qa/'Performance/S1/Machine.json')
    require(len(cost)==98 and len(views)==27 and len(swaps)==24,'tables')
def draw_cover():
    chapter(1,'第 2 段階     /     流動観察室',True)
    write(56,177,'ケムリウロ',72,ink,'Sho')
    write(901,172,'紫煙の輪郭と、二つの渦の受け渡し',23,gold,'Futo','r')
    write(58,223,'左は 39efde5 の C、右は改良 C。南西を向く同じ姿勢を、同じ時刻で比べます。',21,ink)
    shot('Match.jpg',56,256,848,477,films('Match'))
    note(56,768,848,'Godot 実画面  ｜  画像を押すと比較映像が開きます。各ページ末尾に関連資料へのリンクがあります。')
    unit('01',834,'頭頂','紫の煙がせり上がり、先端が内側へ折り返します。')
    unit('02',899,'胴の中央','奥の煙が手前へ張り出し、下を通って内側へ巻き込みます。')
    unit('03',964,'尾','移動に遅れて外へ伸び、濃い筋を残して薄い部分からほどけます。')
    ln(56,1005,904,1005,edge)
    write(56,1052,'本編から独立した Godot 4.7.2 プロジェクトです。',21,ink,'Futo')
    button(56,1090,270,'新旧を比べる',films('Match'),True)
    button(345,1090,270,'実際の操作を見る',films('Play'))
    button(634,1090,270,'試作 ZIP を開く',raw+'Godot-31.zip')
def draw_views():
    chapter(2,'01    /    方位と縮尺')
    title('8方向で、同じ個体を追う','上は図鑑の待機、下は野外移動。どちらも配布用 ZIP を F5 で起動した画面です。')
    shot('Eight.png',56,242,848,477,films('Rose'))
    note(56,752,848,'上段は北・北東・東・南東、下段は南・南西・西・北西。背を向けると金の目は隠れます。')
    shot('Walk8.jpg',56,785,414,180,raw+'Media/Walk8.jpg')
    write(504,812,'野外の等倍表示',24,ink,'Futo')
    write(504,861,'WASD を押している間に撮影。',19,ink)
    write(504,895,'同じ大きさの中央部を切り出し、',19,ink)
    write(504,929,'図鑑と同じ方位順で並べました。',19,ink)
    note(56,1018,846,'平行投影の俯角は約 34.37°。等倍は1コマ 160 px、引きは 80 px。煙の先は枠の外にも伸びます。')
    note(56,1050,846,'向きと動作は同じ本体の 145 姿勢 × 8 方向から選びます。角度ごとに煙の重なりと目の隠れ方が変わります。')
    button(56,1092,270,'8方向の動画',films('Rose'),True)
    button(345,1092,270,'待機の原寸 PNG',raw+'Media/Eight.png')
    button(634,1092,270,'移動の原寸 PNG',raw+'Media/Move.png')
def draw_banks():
    chapter(3,'02    /    受け渡し',True)
    title('先の煙が薄れる間に、次が育つ','頭、胴、尾にそれぞれ A と B の流れがあります。ここでの A・B は二つの煙を指します。')
    shot('Banks.jpg',56,234,848,477,films('Banks'))
    write(56,765,'南西向きの頭頂    /    煙の濃さと広がり',23,ink,'Futo')
    for j,(s,col) in enumerate([('煙 A',gold),('煙 B',mist)]):
        x=716+104*j
        ln(x,756,x+25,756,col,4)
        write(x+35,763,s,18,col,'Futo')
    data=[r for r in dating if r['lane']=='crown']
    require(len(data)==720,'samples')
    x,y,w,h=71,793,818,126
    rect(x,y,w,h,shade)
    for k in [0,1,2,3,4,5,6]:
        u=x+k*w/6
        ln(u,y,u,y+h,edge,.9)
        write(u,y+h+26,str(k)+' 秒',15,sub,'Yu','c')
    for k in (0,.5,1):
        ln(x,y+h*k,x+w,y+h*k,edge,.9)
    for label,col in [('areaA',gold),('areaB',mist)]:
        v=[float(z[label]) for z in data]
        path=[(x+w*i/(len(v)-1),y+h-4-(h-8)*z/max(v)) for i,z in enumerate(v)]
        page.draw_polyline(path,color=c(col),width=3)
    total=sum(int(r['dominance_changes']) for r in swaps)
    miss=sum(int(r['no_signal']) for r in swaps)
    fail=sum(int(r['warnings']) for r in swaps)
    write(56,997,f'全方向で {total} 回の交代。重なり不足は {fail} 回、両方が途切れた時刻は {miss} 回。',22,ink,'Futo',cap=848)
    note(56,1034,848,'線は画面から読んだ各煙のアルファ合計を、各自の最大値で割った値です。6秒間を 120 Hz で採取しました。')
    note(56,1062,848,'上の動画は 1/4 速で、帯は合成前の強さです。下のグラフとは時刻と縦軸の意味が異なります。')
    button(56,1092,408,'1/4 速で交代を追う',films('Banks'),True)
    button(484,1092,420,'8方向・3部位の判定表',tree+'Checks/Compass/Compass.csv')

def draw_reach():
    chapter(4,'03    /    輪郭と目')
    title('どこまで形が変わったか','離れた小さな煙と地面の影を切り、同じ場所で待機する両個体の輪郭を読みました。')
    shot('Route.jpg',56,234,848,477,films('Match'))
    note(56,744,848,'白線は設計した流路です。下表ではガイドを消し、透明な背景に描かれた本体を計測しました。')
    at=[71,421,559,722,885]
    row(794,['観察条件','横幅  旧 C','改良 C','頭頂  旧 C','改良 C'],at,strong=True,font=18)
    ln(56,812,904,812,edge)
    def get(kind,hd):
        data=outlines[kind]
        return [nice(mean(float(v[z]) for v in data if v['variant']==s and (hd=='all' or hd==v['direction'])),1)
            for z in ['width_range_px','top_range_px'] for s in ['39efde5','C2']]
    for j,(name,motion,d) in enumerate([('等倍    /    南西','idle','SW'),('等倍    /    8方向平均','idle','all'),('引き    /    8方向平均','tiny','all')]):
        row(849+48*j,[name,*get(motion,d)],at,strong=True,sketch=(j!=1),hi=2,font=20)
    goldrow=next(r for r in outlines['idle'] if r['variant']=='C2' and r['direction']=='SW')
    write(56,1002,'南西の金色の目の中心差は、比較できたコマの 99％ で '+nice(goldrow['gold_centroid_p99_px'],2)+' px 以内。',21,ink,'Futo',cap=844)
    note(56,1040,848,'表の単位は px。12秒間・360コマでの最大値と最小値の差です。頭頂は煙の上端の高さを見ています。')
    note(56,1068,848,'アルファ 96/255 以上が3点以上ある行と列を使用。目は金色に当たる画素の重心を比べた近似です。')
    button(56,1095,408,'新旧の動きを比べる',films('Match'),True)
    button(484,1095,420,'全方向の記録',tree+'Checks/Evidence/idle.csv')
def draw_layers():
    chapter(5,'04    /    描画の内訳',True)
    title('中心を保ち、外側を動かす','左上から本体、頭頂、胴、尾。下段は金の目、ちぎれる煙、地面の影、合成した姿です。')
    shot('Pieces.jpg',56,234,848,477,films('Pieces'))
    info=[
        ('立体と格子','3か所 × 2本 × 25姿勢を8方向に焼き、格子の頂点で大きく曲げます。'),
        ('流路','流れの向きと根元からの距離を、各方向で別々に記録します。'),
        ('UV の歪み','流路に沿って模様を運び、前後のコマで同じ場所を対応させます。'),
        ('部分的な消散','明るい筋を長く残し、間の薄いところは先に背景を透かします。'),
        ('補助粒子','本体を離れた小さな煙に限定。目と地面の影は別に描きます。')]
    for i,(t,b) in enumerate(info):unit(f'{i+1:02}',772+62*i,t,b)
    ln(56,1053,904,1053,edge)
    button(56,1092,270,'分解した動画',films('Pieces'),True)
    button(345,1092,270,'調整画面',raw+'Media/Tune.jpg')
    button(634,1092,270,'手順と制作元',tree+'Studio')
def value(method,count,action='idle',zoom=1.,key='fps',digits=1):
    return nice(cost[method,action,count,zoom][key],digits)
def draw_three():
    chapter(6,'05    /    描画方法')
    title('粒子・流れ・複合を見比べる','第2段階の T 画面では、同じ本体でどの処理が見た目に効くかを切り替えます。')
    shot('Three.jpg',56,232,848,477,films('Three'))
    note(56,743,848,'ここでの A・B・C は描画方式です。第1段階の旧 C と今回の C の直接比較は1ページ目から開けます。')
    x=[70,696,882]
    row(798,['方式と残る動き','横幅の変化','10体の FPS'],x,font=17,strong=True)
    ln(56,817,904,817,edge)
    labels=['A   粒子中心    /    小さな離煙が先に目に入る','B   流れ中心    /    内部の模様が連続して流れる','C   複合       /    頭と尾の形が大きく変わる']
    for i,(key,var,z) in enumerate([('A','A','effects_ab'),('B','B','effects_ab'),('C','C2','effects_old')]):
        change=mean(float(r['width_range_px']) for r in outlines[z] if r['variant']==var)
        row(857+54*i,[labels[i],nice(change)+' px',value(key,10)],x,strong=True,hi=0 if i==2 else None,sketch=i!=1,font=19)
    note(56,1030,848,'横幅は等倍の待機で、各方式の補助粒子を含む8方向平均です。地面の影は除外しました。')
    note(56,1062,848,'FPS は同一背景に10体を表示したときの値です。輪郭の変化量だけで滑らかさを判定することはできません。')
    button(56,1092,408,'3方式の動画',films('Three'),True)
    button(484,1092,420,'計測の条件と結果',tree+'Checks')
def draw_field():
    chapter(7,'06    /    探索時の見え方',True)
    title('草地と水際で、煙を見分ける','翡翠の谷で画面を二分し、同じカメラと時刻で旧 C と改良 C を並べました。')
    shot('Twin.jpg',56,236,848,477,films('Twin'))
    note(56,747,848,'上は拡大表示。下は同じ場所で倍率を変えた比較です。映像の後半では移動と停止の余韻も確認できます。')
    shot('River.jpg',56,787,410,230,films('Twin'))
    shot('Distant.jpg',494,787,410,230,films('Twin'))
    write(56,1059,'等倍     /     160 px',19,ink,'Futo')
    write(494,1059,'引き     /     80 px',19,ink,'Futo')
    button(56,1092,408,'野外で新旧を比較',films('Twin'),True)
    button(484,1092,420,'ほかの4体と見る',films('Field'))
def draw_perf():
    chapter(8,'07    /    性能測定')
    title('多数表示では軽量版を選ぶ','Linux のソフトウェア描画で比較。Windows 実機や実 GPU の予測値には使えません。')
    write(56,271,'待機・等倍での平均 FPS',25,ink,'Futo')
    for j,(label,col) in enumerate([('旧 C',dul),('改良 C',violet),('軽量版',sea)]):
        xx=543+124*j;rect(xx,252,16,16,col);write(xx+25,268,label,18,ink,'Futo')
    units=[1,10,30,60]
    high=max(float(cost[m,'idle',n,1.]['fps']) for m in ('OldC','C','Light') for n in units)
    high=30*max(3,math.ceil(high/30))
    x,y,w,h=161,320,653,311
    for mark in range(0,high+1,30):
        u=x+w*mark/high
        ln(u,y,u,y+h,border)
        write(u,y-11,str(mark),15,dul,'Yu','c')
    for i,n in enumerate(units):
        start=y+i*79+4
        write(57,start+42,f'{n} 体',23,ink,'Futo')
        for j,(m,color) in enumerate([('OldC',dul),('C',violet),('Light',sea)]):
            fps=float(cost[m,'idle',n,1.]['fps'])
            yy=start+21*j
            rect(x,yy,w*fps/high,14,color)
            write(x+w*fps/high+9,yy+13,nice(fps),16,color,'Futo')
    xx=x+60*w/high
    for j in range(0,h,9):ln(xx,y+j,xx,y+j+4,plum,1.35)
    note(56,678,847,'点線は 60 FPS。各条件で24コマの準備後に120コマを計測し、3回のうち中央値の試行を採用しました。')
    write(56,742,'移動・等倍での比較',24,ink,'Futo')
    at=[71,320,455,590,721,885]
    row(793,['方式','1 体','10 体','30 体','60 体','60体 p95'],at,font=18,strong=True)
    ln(56,810,904,810,edge)
    for j,(m,t) in enumerate([('OldC','旧 C'),('C','改良 C'),('Light','軽量版')]):
        row(848+44*j,[t]+[value(m,n,'move') for n in units]+[value(m,60,'move',key='p95_ms')+' ms'],at,strong=True,sketch=j!=1,font=20)
    ll=value('Light',60,key='calls',digits=0)
    cc=value('C',60,key='calls',digits=0)
    write(56,995,f'60体待機時の描画呼び出しは、通常版 {cc} 回、軽量版 {ll} 回。',21,ink,'Futo')
    note(56,1031,845,'表の人数欄は FPS、p95 は95％のフレームが収まる時間。固定背景、操作部を隠した計測です。')
    note(56,1061,845,'1280 × 720、Godot 4.7.2、OpenGL、Mesa llvmpipe、AMD EPYC 9V74、CPU 割り当ては4コア相当。')
    button(56,1092,408,'全条件の計測表',tree+'Checks/Performance/Tables.md',True)
    button(484,1092,420,'操作画面と野外の実測',tree+'Checks/Screens/Screens.md')

def draw_load():
    chapter(9,'08    /    起動と確認',True)
    title('配布用 ZIP から試す','全体を展開し、Kemuriuro-31 / Lab / project.godot を Godot 4.7.2 で開いて F5。')
    shot('F5.jpg',56,237,520,292.5,films('Play'))
    write(609,270,'実操作の録画',23,gold,'Futo')
    secs=round(float(actual['stream']['duration']))
    text=[f'約 {secs} 秒。F5 で開いた画面に', 'キーとマウス入力を送り、', 'ウィンドウを実時間で録画。', 'ほかの7本は同じ Godot の', '描画をコマごとに取得し、','毎秒30コマで再生します。']
    for j,line in enumerate(text):write(609,311+38*j,line,19,ink)
    ypos=596
    for key,t,s in [('V','新旧比較','P で7動作を連続再生。1〜7 で個別に再生します。'),
                    ('G','8方向','矢印キーで向き、J と K で旧 C と改良 C を選びます。'),
                    ('B','煙の交代','頭頂・胴・尾のタブを選ぶと 1/4 速で追えます。'),
                    ('O','層の一覧','L で個別に切り替え、U で調整値を試せます。'),
                    ('F','野外','移動は WASD かクリック。C で左右比較、Tab で倍率変更。'),
                    ('M','多数表示','Enter で個体数を変え、I で軽量版を選びます。')]:
        unit(key,ypos,t,s)
        ypos+=57
    ln(56,938,904,938,edge)
    write(56,990,'軽量版の対象は待機と移動です。攻撃などでは個別の描画に戻ります。',22,ink,'Futo',cap=846)
    note(56,1031,847,'本編のデータやセーブは読み書きしません。試作で観察する野外には戦闘や採取の判定を入れていません。')
    note(56,1064,847,'正式な導入は未実施。ゲームと同時に描画したときの負荷と Windows 実機での挙動は未確認です。')
    button(56,1092,270,'実操作の録画',films('Play'),True)
    button(345,1092,270,'起動ガイド',tree+'Play.txt')
    button(634,1092,270,'全資料を開く',tree)
def build():
    global doc,face,raw,tree
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dest',type=Path)
    parser.add_argument('--ref',default='hakobune-pc')
    o=parser.parse_args()
    require(not o.dest.exists(),'Use a new path for this edition.')
    require(re.fullmatch('[a-zA-Z0-9_-]+',o.ref),'Invalid revision')
    raw,tree=base(o.ref),base(o.ref,True)
    read_metrics()
    with tempfile.TemporaryDirectory() as temp:
        doc=fitz.open()
        face=fonts(temp)
        doc.set_metadata({'title':'ハコ舟 ｜ 図鑑31 ケムリウロ　第2段階','author':'ハコ舟 開発資料',
                         'subject':'流動観察室の操作、描画、比較と検証','keywords':'Godot, Kemuriuro, ハコ舟'})
        for fn in (draw_cover,draw_views,draw_banks,draw_reach,draw_layers,draw_three,draw_field,draw_perf,draw_load):fn()
        names=['ケムリウロ','8方向','煙の交代','輪郭と目','7つの層','3つの描画方式','野外の比較','性能測定','起動と操作']
        doc.set_toc([[1,title,i+1] for i,title in enumerate(names)])
        doc.save(o.dest,garbage=4,deflate=True,deflate_fonts=True,deflate_images=True)
        doc.close()
    with fitz.open(o.dest) as pdf:
        n=sum(len(p.get_links()) for p in pdf)
        assert len(pdf)==9 and n>=25
        print(o.dest.name,len(pdf),'pages',n,'links',o.dest.stat().st_size,'bytes')
if __name__=='__main__':build()
