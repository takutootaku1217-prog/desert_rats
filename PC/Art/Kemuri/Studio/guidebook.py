"""Layout the mobile review booklet. Uses the published captures and measurement tables.
Python 3, fonttools, pymupdf and Debian fonts-noto-cjk. Target an unused output path.
    python3 Studio/guidebook.py /tmp/Kemuriuro.pdf
"""
from pathlib import Path
import sys, os, io
import fitz
from fontTools import subset
from fontTools.ttLib import TTFont
root=Path(__file__).resolve().parents[1]
sys.dont_write_bytecode=True
sys.path.insert(0,str(root/'Checks'))
from summarize import bucket, fps, med, validate
assert len(sys.argv)==2 and not Path(sys.argv[1]).exists()
n=validate()
media=root/'Media'
book=fitz.open()
book.set_metadata({'title':'ケムリウロ　煙の体をどう描くか','author':'ハコ舟','subject':'第31番　独立した描画観察室　Godot 4.7.2'})
glyphs=Path(__file__).read_text(encoding='utf8') + ''.join(map(chr,range(32,127)))+'　◎×→・／、。倍'
fontset={}
for face,stem in zip(('Go','Bold','Min'),('SansCJK-Regular','SansCJK-Bold','SerifCJK-Bold')):
    path=Path(os.getenv('NOTO_DIR','/usr/share/fonts/opentype/noto'))/('Noto'+stem+'.ttc')
    font=TTFont(path,fontNumber=0)
    cutter=subset.Subsetter()
    cutter.populate(text=glyphs)
    cutter.subset(font)
    out=io.BytesIO()
    font.save(out)
    b=out.getvalue()
    fontset[face]=(b,fitz.Font(fontbuffer=b))
ink='2c192a'; deep='231727'; gold='ffc867'; line='dac4ad'; pagebg='fff4df'; red='934532'
muted='6b4b4a'; white='fff6e6'; purp='563550'; soft='e6c9bc'
base='https://github.com/takutootaku1217-prog/desert_rats/'
tree=base+'tree/hakobune-pc/PC/Art/Kemuri/'
blob=base+'blob/hakobune-pc/PC/Art/Kemuri/'
web='https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri/Media/'
def rgb(c):
    return tuple(v/255. for v in bytes.fromhex(c))
def pad(x,y,w,h,c):
    p.draw_rect(fitz.Rect(x,y,x+w,y+h),color=None,fill=rgb(c))
def link(x,y,w,h,url):
    p.insert_link({'kind':fitz.LINK_URI,'uri':url,'from':fitz.Rect(x,y,x+w,y+h)})
def tx(x,y,s,z=13,c=ink,f='Go',a=0,maxw=None):
    font=fontset[f][1]
    length=font.text_length(s,fontsize=z)
    if maxw and length>maxw:
        z*=maxw/length
        length=maxw
    assert z>=9.3 and x-a*length>=0 and x+(1-a)*length<=540,(z,x,length,s)
    assert all(font.has_glyph(ord(ch)) for ch in s),(s,[ch for ch in s if not font.has_glyph(ord(ch))])
    p.insert_text((x-length*a,y),s,fontname=f,fontsize=z,color=rgb(c))
def snap(name,y,w=482):
    left=(540-w)*.5
    p.insert_image(fitz.Rect(left,y,left+w,y+w*9/16),filename=str(media/(name+'.jpg')))
    link(left,y,w,w*9/16,web+name+'.jpg')
def tag(x,y,w,title,url,dark=True):
    pad(x,y,w,34,gold if dark else ink)
    tx(x+w/2,y+22,title,12.3,ink if dark else white,'Bold',.5,w-16)
    link(x,y,w,34,url)
def page(title,aside,dark=False):
    global p
    p=book.new_page(width=540,height=810)
    for face,(data,_) in fontset.items():p.insert_font(fontname=face,fontbuffer=data)
    pad(0,0,540,810,deep if dark else pagebg)
    no=len(book)
    accent=gold if dark else red
    t=white if dark else ink
    sep=purp if dark else line
    tx(29,34,'ハコ舟　 /　砂の大地の生き物たち',11.4,accent,'Bold')
    tx(511,34,'No. 31   /   '+aside,10.5,accent,'Bold',1)
    pad(29,45,482,1,sep)
    tx(29,84,title,24,t,'Min')
    pad(29,769,482,1,sep)
    tx(29,791,'ケムリウロ     ／     Godot  4.7.2     ×     1280  ×  720',10.2,accent)
    tx(511,791,f'{no:02}    /    09',10.8,accent,'Bold',1)
    link(20,771,310,32,tree)
def section(y,num,name,desc):
    pad(29,y-18,29,26,ink)
    tx(43.5,y+1,num,13,gold,'Bold',.5)
    tx(69,y+1,name,15,red,'Bold')
    tx(69,y+24,desc,12.35,ink,'Go',0,442)
page('ケムリウロ','幻の影',True)
tx(511,83,'煙のように現れては消える幻の影',12.4,white,'Min',1)
snap('Cover',107)
tx(29,409,'金色の目を追うと、煙の進む向きがわかる。',16.2,gold,'Min')
tx(29,435,'暗い芯はゆっくり膨らみ、上の渦は遅れてほどけます。後ろ姿では尾が目印です。',12.1,white,'Go',0,481)
snap('Compass',457)
tx(29,752,'画像をタップすると原寸表示、各ページ左下から制作資料を開けます。',10.7,soft)
page('同じ攻撃を、三つの方法で','形と動き')
snap('Methods',105)
section(411,'A','立体を焼き出す','顔が低く沈み、圧縮した体が勢いよく伸びます。毎回同じ形を再現できます。')
section(478,'B','方向ごとの一枚に流れをつける','渦が細かく動き続けます。体が奥へ折り重なる動きでは、厚みが弱まります。')
section(545,'C','立体の動きに流れと粒子を重ねる','目の形を保ち、放出の後も煙だけがちぎれて残ります。主役にはこの設定を推します。')
pad(29,601,482,1,line)
tx(29,633,'見るところ',15,red,'Bold')
tx(29,658,'1.60秒の攻撃のうち、約0.53秒がため、約0.83秒が放出です。',13)
tx(29,680,'停止中はコンマとピリオドで少しずつ時刻を動かせます。',13)
tag(29,711,231,'3方式の比較映像を開く',web+'Compare.mp4',False)
tag(280,711,231,'立体の全周を開く',web+'Orbit.mp4',False)
page('どこまでが体で、何が流れるか','描画の分解')
snap('Parts',105)
for i,(key,v) in enumerate([
 ('立体','55個の形を組み、渦の向き、膨らみ、尾の遅れを立体側でつけます。'),
 ('流れ','赤と緑に進む向き、青に動きやすさを記録。顔の周囲を安定させます。'),
 ('輪郭','中心は小さく、端は大きく揺らします。隣のコマへ向かう形の変化も補正。'),
 ('粒子','尾や縁から細い渦が離れます。消失では外へ、再出現では芯へ移動します。'),
 ('両目','立体から投影した位置に描きます。横向きは片目、背面は隠します。'),
 ('合成','暗い芯と明るい筋を透過合成。地面に独立した影を描き、浮く高さを示します。')]):
    y=408+i*47
    tx(29,y,f'{i+1:02}',12,red,'Bold')
    tx(56,y,key,13.2,ink,'Bold')
    tx(107,y,v,11.9,ink,'Go',0,405)
    pad(29,y+18,482,.6,line)
tag(29,711,231,'拡大と4材質の映像を開く',web+'Detail.mp4',False)
tag(280,711,231,'制作手順を読む',tree+'Studio/',False)
page('尾をたどって、半周する','動作と方向')
snap('Motions',104)
tx(29,402,'絵の下の点は、それぞれの動作をどこで止めたかを示します。',12.3,ink,'Go',0,480)
tx(29,431,'西から東へ　／　左から約50ミリ秒ごと',14.3,red,'Bold')
for name,label,y in [('Old-turn','改修前　振り向く途中で先の尾と次の尾が重なる',457),
                     ('New-turn','改修後　手前を経由して尾がひと続きで回る',553)]:
    tx(29,y,label,12.5,ink,'Go',0,480)
    pad(29,y+8,482,61,'f4debc')
    p.insert_image(fitz.Rect(29,y+8,511,y+68.25),filename=str(media/(name+'.png')))
    link(29,y+8,482,61,web+name+'.png')
from optics import probe, window
case=root/'Checks'
a=window(probe(case/'Before.csv.gz',794)['C'],943,975)[2]
b=window(probe(case/'After.csv.gz',0)['C'],943,975)[2]
tx(29,655,f'反転中の重心移動は、最も大きい箇所で {a:.2f} px から {b:.2f} px に減りました。',12.6,ink,'Go',0,481)
tx(29,679,'C を8方位から動かし、床影を除いた透明度の重心を 1/60 秒刻みで検査しました。',11.4,muted,'Go',0,481)
tag(29,711,231,'4方向の切り返しを開く',web+'Reversal.png',False)
tag(280,711,231,'旋回の記録を見る',blob+'Checks/Optics.md',False)
page('一周しても、煙は流れるか','待機の反復',True)
snap('Loops',105)
import csv
from statistics import median
with (case/'Loops.csv').open(encoding='utf8') as stream:
    pairs=list(csv.DictReader(stream))
assert len(pairs)==1152 and all(x['eyes_equal']=='1' for x in pairs)
tx(29,405,'0.40秒と2.96秒。姿勢を同じにして、床影と粒子を隠しました。',13.4,gold,'Bold',0,482)
tx(29,432,'左の2列は拡大した姿。右の2列が色と濃さの違いを強調した図です。',12.1,white,'Go',0,482)
tx(29,454,'金は色が変わったところ、赤は濃くなったところ、水色は薄くなったところです。',12.1,white,'Go',0,482)
tx(29,496,'等倍の待機を1周ずつ隔てて比べると',15.2,gold,'Min')
for j,m in enumerate('ABC'):
    rows=[x for x in pairs if x['edge']=='160' and x['clip']=='idle' and x['mode']==m]
    assert len(rows)==96
    delta=median(int(x['abs_alpha'])*100./int(x['union_alpha']) for x in rows)
    y=511+j*31
    tx(29,y+19,m,13.6,white,'Bold')
    tx(62,y+19,['立体焼き出し','シェーダー','複合'][j],12.6,soft)
    pad(184,y+7,245,10,'482c46')
    if delta>0:pad(184,y+7,delta*245/20.,10,gold)
    assert delta<=20
    tx(511,y+19,f'{delta:.2f} %',13.6,gold,'Bold',1)
tx(29,626,'棒は濃さの変化。各画素の透明度の差を、濃い方の合計で割った値の中央値です。',11.2,soft,'Go',0,482)
tx(29,647,'8方向 × 4時点 × 3組。目の層だけを重ねると、どの方式でも同じ位置に残りました。',11.2,soft,'Go',0,482)
tx(29,675,'動きの自然さは、変化の大きさに加えて動画でも見比べてください。',12.6,white,'Go',0,482)
tag(29,711,231,'同じ姿を原寸で見る',web+'Loops.jpg')
tag(280,711,231,'全1,152組の結果を開く',blob+'Checks/Loops.md')
page('同じ渦で材質を試す','材質の再利用')
snap('Substances',105)
tx(29,403,'O キーで切り替え。立体と目を共通にして、流れと放出する粒子を変えました。',12.7,ink,'Go',0,482)
for i,(m,label) in enumerate([
 ('煙','渦を外へ開きます。周囲からほどけた小さな煙は薄くなりながら消えます。'),
 ('炎','上へ引き延ばし、明るい筋だけを短く光らせます。火の粉は軽く上昇します。'),
 ('霧','輪郭は薄く、流れは横長に。外側を薄めても目には同じ明るさを残します。'),
 ('水','反射に細い波を加えます。飛沫は移動の勢いを受けて弧を描いて落ちます。')]):
    yy=451+48*i
    tx(29,yy,m,17,red,'Min')
    tx(65,yy,label,12.3,ink,'Go',0,443)
    pad(29,yy+19,482,.54,line)
tx(29,651,'上段は拡大、下段は等倍。粒子は単体・通常倍率の設定数、流速と変形量は係数です。',11.6,muted,'Go',0,482)
tx(29,675,'炎・霧・水は同じ体積での見本です。別種のシルエットや専用動作は次の工程です。',11.6,muted,'Go',0,482)
tag(29,711,231,'4種類の設定を開く',blob+'Lab/Art/Materials.json',False)
tag(280,711,231,'流れの処理を読む',blob+'Lab/Code/FlowInk.gdshaderinc',False)
page('森で見る、等倍と引きの違い','野外の大きさ',True)
tx(29,110,'等倍　／　巨樹の森床',12.5,gold,'Bold')
snap('Grove',121)
tx(29,424,'引き　／　0.5倍',12.5,gold,'Bold')
snap('Far',435)
tx(29,733,'左右はザグラ、ハネリ、トゲラ、アオガミオオカミ。中央がケムリウロです。',12.3,white,'Go',0,482)
tx(29,753,'この観察室の最小倍率では、目の占める面積を補って遠くからも判別しやすくしました。',11.4,soft,'Go',0,482)
page('体数と描画時間の関係','実測')
tx(29,112,'Linux  ／  AMD EPYC 9V74  ／  Mesa llvmpipe  ／  ソフトウェア描画',12.2,muted,'Bold')
tx(29,137,'待機時の平均FPSを5回測り、中央値を掲載。右端は60体でのフレーム時間です。',12,ink,'Go',0,482)
for i,z in enumerate((1.,.5)):
    y=166+i*200
    pad(29,y,482,32,ink)
    tx(42,y+21,'等倍' if z==1 else '0.5倍',13,gold,'Bold')
    for j,k in enumerate(['1体','10体','30体','60体','p95  ms']):
        tx([170,241,311,383,495][j],y+21,k,12,white,'Bold',1)
    for j,m in enumerate('ABCK'):
        yy=y+32+j*34
        if m=='C':pad(29,yy,482,34,'ffdf9c')
        tx(42,yy+22,m if m!='K' else 'C 軽量',13,ink,'Bold')
        for k,count in enumerate((1,10,30,60)):
            v=bucket(False,m,z,count)
            tx([170,241,311,383][k],yy+22,f'{fps(v):.1f}',13.9,ink,'Bold' if m=='C' else 'Go',1)
        tx(495,yy+22,f"{med(v,'p95_ms'):.2f}",13,muted,'Go',1)
        pad(29,yy+33.55,482,.55,line)
tx(29,574,'近くでは C、群れでは軽量設定も候補に',16,red,'Min')
tx(29,604,'p95 は遅い側の5%との境目です。60 FPSの予算は1フレーム約16.67 ms。',12.5,ink,'Go',0,482)
tx(29,629,'60体・等倍はこの環境で目標に届きません。軽量設定は流れの参照と粒子を減らします。',12.5,ink,'Go',0,482)
tx(29,654,'各方式で同じ配置に固定。移動姿勢、個別描画、背景だけの数値は下の資料に収録。',12.5,ink,'Go',0,482)
tx(29,679,'Windows実機と実GPUは未測定です。動画の再生速度は計測値に含めていません。',12.5,ink,'Go',0,482)
tag(29,711,482,f'全 {n:,} フレームの集計と計測条件を開く',blob+'Checks/Summary.md',False)
page('観察室の歩き方','操作')
tx(29,117,'Windows版では展開後の Kemuriuro.exe、Godot版では Lab/project.godot を開いて F5。',12,muted,'Go',0,482)
for i,(key,what,how) in enumerate([
 ('V','方法を比べる','3方式を同じ向き、同じ時刻に合わせます。'),
 ('Z   /   L','拡大と分解','先端の渦、目の輪郭、離れていく煙を拡大します。'),
 ('G','8方向','左右キーで向きを、Tab で表示倍率を変更します。'),
 ('F','野外','矢印キーかマウスで移動。N で既存の4体を切り替えます。'),
 ('1 - 7','動作を指定','待機、移動、停止、攻撃、被弾、消失、再出現の順です。'),
 ('R','通しで再生','Space で停止、T でゆっくり再生します。'),
 ('M','群れ','Enter で体数、K で C の軽量設定、I でまとめ描きを切り替えます。'),
 ('A B C','描画方式','方式を選んで角度や倍率を変え、同じ部分を見比べます。'),
 ('O','材質','煙・炎・霧・水の設定を同じ体で試します。'),
 ('/','操作一覧','Esc で一覧を閉じます。Home で野外の位置を戻せます。')]):
    y=160+i*49
    pad(29,y-19,59,28,ink)
    tx(58.5,y,key,12.2,gold,'Bold',.5)
    tx(101,y,what,12.4,red,'Bold')
    tx(204,y,how,11.3,ink,'Go',0,307)
    pad(29,y+19,482,.5,line)
tx(29,662,'本編とは別の検証用プロジェクトです。戦闘やセーブへの接続はありません。',12.2,muted,'Go',0,482)
tag(29,695,148,'8方向の映像',web+'Directions.mp4',False)
tag(196,695,148,'F5からの操作録画',web+'Controls.mp4',False)
tag(363,695,148,'プロジェクト',tree,False)
book.set_toc([[1,title,i+1] for i,title in enumerate(['ケムリウロ','三つの方法','描画の分解','動作と方向','待機の反復','材質の再利用','野外の大きさ','実測','操作'])])
book.save(sys.argv[1],clean=True,garbage=4,deflate=True)
print(len(book),'pages',n,'samples')
