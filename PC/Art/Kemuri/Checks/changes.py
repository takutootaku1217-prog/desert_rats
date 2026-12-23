"""Recompute the switch and area tables. python3 changes.py > a-new-file.md"""
import csv
import pathlib
import statistics

ROOT=pathlib.Path(__file__).resolve().parent

def load(p):
    with p.open(encoding='utf8') as stream:
        return list(csv.DictReader(stream))

def header(label):
    print('| '+label+' | 指示直後の中央値 ms | 直後の最大 ms | 全体の最長 ms | 50 ms超／全フレーム |')
    print('|:--|'+'--:|'*4)

def row(label,data):
    assert len(data)==14 and len({(q['round'],q['action']) for q in data})==14
    first=[float(q['first_ms']) for q in data]
    n=sum(int(q['n']) for q in data)
    above=sum(int(q['over50']) for q in data)
    peak=max(float(q['max_ms']) for q in data)
    print(f"| {label} | {statistics.median(first):.1f} | {max(first):.1f} | {peak:.1f} | {above} ／ {n} |")

def check():
    print('''# 操作直後の引っかかりを調べる

[再検査用スクリプト](Switches.gd)　・　[実時間での操作映像](../Media/Controls.mp4)　・　[読み込み後の負荷](Summary.md)

1280×720、Linux ソフトウェア描画、UIあり、60 FPS設定。観察室を標準の表示経路で起動した。3方式の比較、8方向一覧、森で既存4体と並ぶ野外の順に開き、各画面で待機から再出現まで7動作を2周した。画面の操作コマンドをコードから呼び、指示開始から次の描画完了までを測った。入力機器やディスプレイを含む応答時間、アプリ起動、各画面に入るまでの時間は含まない。

## 8方向一覧の変化

同じアニメーションで、圧縮した先読みの有無、展開する順序、描画範囲を変えた。各段階は別時刻の1回ずつで、14回の切り替えを集計。動きの異なる7種類を含むため、中央値は同じ入力を14回行った時間とは異なる。共有環境の負荷も変動する。
''')
    header('処理')
    names=['変更前','圧縮データをメモリに準備','次の動作を予測','表示指示の優先順を調整','本体・影の範囲も調整']
    runs=sorted((ROOT/'Switch').glob('*.csv'))
    assert len(runs)==len(names)
    for name,filename in zip(names,runs):
        raw=load(filename)
        assert len(raw)==42
        row(f'[{name}](Switch/{filename.name})',[r for r in raw if r['view']=='eight'])
    print('''
## 採用した試作の3画面

切り替えの瞬間と、途中のコマ落ちを分けて見る。動作の途中でも重いフレームが残る。
''')
    header('画面')
    for screen,desc in [('compare','V　3方式'),('eight','G　8方向'),('field','F　野外')]:
        row(desc,[q for q in raw if q['view']==screen])
    print('''
- 必要な方位から別スレッドで WebP を展開して FastLZ で RAM に保持する。元の ZIP はそのまま。上限48 MiB。8方向を準備したときの圧縮データは45,431,958バイト（約43.33 MiB）。別途、描画用シートの管理枠は116 MiB。これはアプリ全体のメモリ上限ではない。
- 次の動作に備え、等倍の本体と影をコマ間補正より優先して準備する。未準備の入力も受け付ける。対象は対話時の表示。検査・動画書き出しや一定負荷試験ではこの操作予測を止めている。
- 最初の2回と後の3回の間でほかの材質の見本も改善した。どの回も同じ紫の煙を表示。先読みと影の計算を変えた版で、[3方式の操作画面](../Media/F5.jpg) と [動作](../Media/Motions.jpg) を再確認した。
- 最後の2試作では first_reads が最初の区間の登録数、sync_calls と sync_ms が動作全体で同期的に取得した回数と所要時間の合計。new_sheets は先読みを含む登録数。読み込み数だけでは待ち時間を表さない。

## 見えている煙を切り落としていないか

[テスト](Extents.gd)　・　[全108条件](Extents.csv)''')
    extents=load(ROOT/'Extents.csv')
    assert len(extents)==3*12*3
    assert sum(int(x['changed_over_8']) for x in extents)==0
    ratio=statistics.mean(float(x['draw_fraction']) for x in extents)
    worst=max(int(x['alpha_peak']) for x in extents)
    print(f"""
3方式、12種類の動作のつなぎ、経過16%・50%・85%、8方向。計{8*len(extents):,}組。本体と床影だけを同一座標に置き、描画範囲の制限あり・なしをそれぞれ描いた。208角の区画内の全画素で比較し、アルファの差は最大{worst}/255、8を超えた画素は0。等倍160角の切り替え標本で、色や別の倍率はこの計算に含まない。最初の上下2段に並べる試験では1画素だけ差が9となり、画面上の座標を揃えるため同じ場所で2回描いて比較した。

本体と床影の四角形の合計面積は平均で全体の {ratio*100:.1f}%。描画範囲から求めた幾何学的な比率で、フレーム時間の削減率を示す数値ではない。""")

if __name__=='__main__':
    check()
