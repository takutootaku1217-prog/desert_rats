"""Build GitHub entries and the standalone character index from a single catalogue.
No network requests. Python 3.10+ for Markdown and HTML, Node/Playwright for PDF.
"""
import argparse, base64, json, re, subprocess, zipfile
from pathlib import Path, PurePosixPath
from urllib.parse import quote

BASE=Path(__file__).resolve().parent.parent
PC=BASE.parent
ROOT=PC.parent
REPO='takutootaku1217-prog/desert_rats'
BRANCH='hakobune-pc'
URL='https://github.com/'+REPO
RAW='https://raw.githubusercontent.com/'+REPO+'/'+BRANCH+'/PC/'
GRAPHIC='Characters/Book.pdf'
VIEWER='Characters/Viewer.zip'
def die_if(test,msg):
    if test:raise ValueError(msg)
def check_path(path):
    p=PurePosixPath(path)
    die_if(not path or '..' in p.parts or p.is_absolute() or '\\' in path or not re.fullmatch(r'[a-zA-Z0-9_./-]+',path),path)
    if path.endswith('/'):
        die_if(not any(z.startswith(path) and z!=path for z in known),'Unknown folder '+path)
    else:die_if(path not in known,'Not found '+path)
    return path
def url(p):
    kind='tree' if p.endswith('/') else 'blob'
    if p.lower().endswith(('.mp4','.zip','.blend','.pdf','.webp')):
        return RAW+quote(p)
    return f"{URL}/{kind}/{BRANCH}/PC/{quote(p)}"
def mdlink(label,path):
    return f'[{label}]({url(path)})'
def tag(r):
    return ('図鑑'+r['number']+'　' if r.get('number') else '')+r['name']
def named_files():
    try:
        items=subprocess.check_output(['git','-C',str(ROOT),'ls-files','-z','--','PC/'],stderr=subprocess.DEVNULL).decode('utf8')
        if items:return {s[3:] for s in items.split('\0') if s.startswith('PC/')}
    except (FileNotFoundError,subprocess.CalledProcessError):pass
    return {p.relative_to(PC).as_posix() for p in PC.rglob('*') if p.is_file()}
known=named_files()
known.update(p.relative_to(PC).as_posix() for p in BASE.rglob('*') if p.is_file())
def validate():
    ids=set()
    for gid,g in groups.items():
        die_if(not re.fullmatch('[a-z][a-z0-9-]*',gid),gid)
        die_if(g['theme'] not in ('jade','clay','fern','plum','bronze'),gid)
    for r in records:
        id=r['id']
        die_if(id in ids or not re.fullmatch('[a-z][a-z0-9-]*',id),'Duplicate or invalid '+id)
        ids.add(id)
        die_if(r['group'] not in groups,'Missing group '+id)
        die_if(id.startswith(('index','history')),'Reserved ID '+id)
        for key in ('name','role','motion','description','keywords','edition','keys','test','face','video','source','sprite','more','hint'):
            die_if(key not in r,'Missing '+key+' '+id)
        die_if(not isinstance(r['keywords'],list) or any(not isinstance(s,str) for s in r['keywords']),'Invalid keywords '+id)
        die_if(type(r['face'])!=int or r['face'] not in range(8),'Invalid direction '+id)
        if r.get('project'):check_path(r['project'])
        if 'placement' in r:
            placement=r['placement']
            die_if(placement['archive']!=r['sprite'][1],'Wrong placement ZIP for '+id)
            prefix=placement['copy_folder']
            scene=placement['scene']
            die_if(not scene.startswith('res://') or '..' in scene,'Invalid scene path for '+id)
            project=PurePosixPath(placement['project'])
            entry=str(project.parent/scene[6:])
            die_if(not entry.startswith(prefix),'Scene outside placement folder')
            with zipfile.ZipFile(PC/check_path(placement['archive'])) as kit:
                die_if(str(project) not in kit.namelist() or entry not in kit.namelist(),'Incomplete placement ZIP')
                local=json.loads(kit.read(str(project.parent/'catalog.json')))
                for key in ('id','name','number','placement'):
                    die_if(local[key]!=r[key],f'Different {key} in placement ZIP for {id}')
        for label,path in [r['video'],r['source'],r['sprite'],*r['more']]:
            die_if(not label or ']' in label or '|' in label,label)
            check_path(path)
        data=(BASE/'Atlas'/(id+'.webp')).read_bytes()
        die_if(data[:4]!=b'RIFF' or data[8:12]!=b'WEBP','Missing art '+id)
        # Godot's 4 by 2 lossless or lossy WebP grid, with or without extended header.
        chunk=data[12:16]
        if chunk == b'VP8X':
            size=tuple(1+int.from_bytes(data[k:k+3],'little') for k in (24,27))
        elif chunk == b'VP8L':
            v=int.from_bytes(data[21:25],'little')
            size=((v&16383)+1,((v>>14)&16383)+1)
        elif chunk == b'VP8 ':
            size=tuple(int.from_bytes(data[k:k+2],'little')&16383 for k in (26,28))
        else:raise ValueError('Unsupported WebP '+id)
        die_if(size!=(1408,704),'Expected a 1408 x 704 sheet for '+id)
        if 'number' in r:die_if(type(r['number'])!=str,'Use quoted book numbers')
    die_if(len({g['id'] for g in settings['groups']})!=len(settings['groups']),'Duplicate group')
def compose():
    active=[r for r in records if not groups[r["group"]].get("archive")]
    earlier=[r for r in records if groups[r["group"]].get("archive")]
    pages={}
    def cover(r):
        id=r['id']
        return ('[![%s　%s](Cards/%s.jpg)](Profiles/%s.md)<br>[%s](Profiles/%s.md)　%s' %
                (tag(r),r['motion'],id,id,r['name'],id,mdlink('▶ 動画',r['video'][1])))
    def grid(items):
        head=['|  |  |','|:---:|:---:|']
        for i in range(0,len(items),2):
            head.append('| '+cover(items[i])+' | '+(cover(items[i+1]) if i+1<len(items) else '　')+' |')
        return '\n'.join(head)
    def block(title,items):
        lines=['## '+title,'']
        for r in items:
            lines+=['- [**'+tag(r)+'**](Profiles/'+r['id']+'.md)　'+r['motion']+'　'+mdlink('動画',r['video'][1])+' ・ '+mdlink(r['source'][0],r['source'][1])]
        return lines+['']
    top=['# ハコ舟　キャラクター図鑑','',
         mdlink('**スマホで読む PDF**',GRAPHIC)+'　・　'+mdlink('**向きを変えて見る PC 用図鑑**',VIEWER)+'　・　[制作元の一覧](Source/)　・　[追加の手順](Add.md)','',
         f'**{len(active)}体** の絵から、8方向の姿・動き・ゲーム素材・制作元を探せます。下には以前の試作 **{len(earlier)}体** と [本編の仲間・生物](Cast.md) もあります。','',
         '狼は「青髪オオカミ」「アオカゼオオカミ」でも同じ [23番](Profiles/aogami.md) です。ケムリウロは [31番の改良C](Profiles/kemuri.md) を先に掲載し、旧版も残しています。','',
         '## 港の仲間と野生生物','',grid(active),'',
         '## 以前の試作','',
         '初期の観察室と歩行試作の記録です。現在のPC版への採用とは分けて保管しています。','']
    for r in earlier:
        top+=['[**'+r['name']+'**](Profiles/'+r['id']+'.md)　'+r['motion']+'　'+mdlink('▶ 動画',r['video'][1])+'　'+mdlink(r['source'][0],r['source'][1]),'']
    top+=['[![以前の試作の一覧](Cards/archive.jpg)](Cast.md)','',
          '## 目的から探す','',
          '- [本編の資料](Cast.md)　ネズ吉、ニコ、モモ、チュー太、翡翠の谷の生き物。コケイノシシとモリイノシシは別々に記録しています。',
          '- [PC版の起動方法](../../README.md)　Godot 4.7.2 で `PC/Hakobune/project.godot` を開いて F5。3 は港、4 は砂原、5 は狼。',
          '- '+mdlink('31番の独立版 ZIP','Art/Kemuri2/Godot-31.zip')+'　展開後、`Kemuriuro-31/Lab/project.godot` を開いて F5。PC版とは別の観察室です。',
          '- '+mdlink('PC 用図鑑 ZIP',VIEWER)+'　展開して `Hakobune.html` をブラウザーで開きます。名前で検索し、向きを変えて比較できます。絵はオフラインで見られます。動画と制作元はGitHubに接続します。','',
          '## 名前から制作元へ','']
    for g in groups.values():
        if g.get('archive'): continue
        rs=[r for r in records if r['group']==g['id']]
        if rs:
            b=block(g['name'],rs)
            b[0]='#'+b[0]
            top.extend(b)
    top+=['---','','[PC採用版へ](../)　・　[素材と制作記録](Source/)　・　[図鑑の登録データ](catalog.json)','']
    pages['README.md']='\n'.join(top)
    body=['# 図鑑の制作元','',
          '[図鑑に戻る](../)　・　[新しく追加するとき](../Add.md)　・　[記録と照合方法](Verification.md)','',
          '絵や名前から制作時のデータに戻れる一覧です。ゲームの表示にはマテリアル、輪郭の処理、シェーダーが加わっています。Blenderの作業画面とは見え方が異なります。','',
          '| キャラクター | 編集できるデータ・原寸 | ゲーム素材 |','|---|---|---|']
    for i,r in enumerate(records):
        g=groups[r['group']]
        id=r['id']
        prev=records[i-1]
        nxt=records[(i+1)%len(records)]
        title=tag(r)
        links=[r['video'],r['source'],r['sprite']]
        nav=f"[← {prev['name']}]({prev['id']}.md)　・　[図鑑の一覧](../)　・　[{nxt['name']} →]({nxt['id']}.md)"
        entry=[nav,'','# '+title,'',
               '**'+g['name']+'　／　'+r['edition']+'**　　'+r['role'],'',
               '　・　'.join(mdlink(label,p) for label,p in links),'',
               '[!['+title+'の8方向と特徴](../Plates/'+id+'.jpg)](../Plates/'+id+'.jpg)','',
               '## '+r['motion'],'',r['description'],'',r['hint'],'',
               '## 動きを見る','',
               '**'+r['keys']+'**　'+r['test'],'']
        if r.get('project'):
            entry += ['[起動する project.godot](../../'+r['project']+')　・　'+('[PC版の開き方](../../../README.md)' if r['project']=='Hakobune/project.godot' else '[流動観察室の開き方](../../Art/Kemuri2/)'),'']
        if r.get('placement'):
            p=r['placement']
            kit=mdlink(*r['sprite'])
            folder=PurePosixPath(p['copy_folder']).name
            entry+=['## フィールドに置く','',
                    f"固定IDは `{id}`。{kit} を展開し、`{folder}` フォルダーを配置先の `project.godot` と同じ階層へコピーします。", '',
                    f"Godot で `{p['scene']}` を2Dシーンへドラッグすると、指定位置が足元になります。", '']
        if r['more']:entry+=['## 関連資料','']+['- '+mdlink(a,b) for a,b in r['more']]+['']
        entry+=['[図鑑用8方向シート](../Atlas/'+id+'.webp) は閲覧用です。ゲーム内の縮尺・影・基準位置には上の素材を使います。','',nav,'']
        pages['Profiles/'+id+'.md']='\n'.join(entry)
        body+=['| ['+title+'](../Profiles/'+id+'.md) | '+mdlink(*r['source'])+' | '+mdlink(*r['sprite'])+' |']
    body+=['','## ファイルを開くとき','',
           '- 黄色目は [通常の立体](yellow.blend) と [採掘用](yellow_pick.blend)。ロボット4体も同じ港の登場順です。画面に使う画像は [PC版の港の仲間帳](../../Hakobune/minamo_cast/) にあります。',
           '- 三種の [制作元 ZIP](Dunes-Cel-Studio.zip) 内で `Studio/ref/release` を開くと、ザグラ、ハネリ、トゲラの .blend があります。[制作手順と再現テスト](../../Art/Sand/) で使う元のZIPを保管しました。',
           '- 狼は [制作記録](../../Art/Sand/Example/)、ケムリウロは [煙の立体](../../Art/Kemuri2/Studio/) と [本体の立体](../../Art/Kemuri/Studio/) が別です。既存のファイルをそのまま参照します。',
           '- ノッポクビとカギヅメは [8方向素材 ZIP](Archive/Valley-RGBA.zip) に本体と影があります。モリイノシシは [Mori17](Archive/Mori17/) に8方向と80 pxの歩行。Godot に取り込む際のシート参照先は `res://Mori17/walk_80.png` です。','',
           'ロボットと黄色目、以前の試作で新たに保管したのは主要な編集用原本と代表的なゲーム素材です。過去の全実験ファイルや全工程の書き出し環境は含めていません。','']
    pages['Source/README.md']='\n'.join(body)
    return pages
def viewer():
    import copy
    data=copy.deepcopy(settings)
    for r in data['items']:
        r["image"]='data:image/webp;base64,'+base64.b64encode((BASE/'Atlas'/(r["id"]+'.webp')).read_bytes()).decode()
        for pair in (r['source'],r['video'],r['sprite'],*r['more']):
            pair[1]=url(pair[1])
        r['git']=url('Characters/Profiles/'+r['id']+'.md')
    template=(BASE/'tools/viewer.html').read_text(encoding='utf8')
    return template.replace('/*CATALOG*/null',json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/'))
def run():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--check',action='store_true')
    ap.add_argument('--preview',type=Path,help='Write a temporary standalone HTML for the print script.')
    args=ap.parse_args()
    validate()
    def save(p,b):
        if args.check:die_if(not p.exists() or p.read_bytes()!=b,'Stale file '+str(p))
        else:
            p.parent.mkdir(parents=True,exist_ok=True)
            if not p.is_file() or p.read_bytes()!=b:p.write_bytes(b)
    for name,content in compose().items():save(BASE/name,content.rstrip().encode('utf8')+b'\n')
    source=viewer().encode("utf8")
    if args.preview:args.preview.write_bytes(source)
    if args.check:
        with zipfile.ZipFile(BASE/'Viewer.zip') as z:
            die_if(z.namelist()!=['Hakobune.html'] or z.read('Hakobune.html')!=source,'Stale viewer')
    else:
        with zipfile.ZipFile(BASE/'Viewer.zip','w') as z:
            f=zipfile.ZipInfo('Hakobune.html',(2026,1,1,0,0,0))
            f.external_attr=0o100644<<16
            z.writestr(f,source,compress_type=zipfile.ZIP_DEFLATED,compresslevel=7)
    print(len(records),'entries,',len(records)*8,'views, one offline viewer')
if __name__=='__main__':
    settings=json.loads((BASE/'catalog.json').read_text(encoding='utf8'))
    groups={g['id']:g for g in settings['groups']}
    records=settings['items']
    run()
