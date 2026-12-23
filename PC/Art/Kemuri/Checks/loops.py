"""Report differences between two passes of the same idle/glide cycle.
Run from Checks with python3 loops.py. Only Python's standard library is needed.
"""
from pathlib import Path
from itertools import product
from statistics import median
from collections import defaultdict
import csv

here = Path(__file__).resolve().parent
headings = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW']
phases = [0.15625, 0.40625, 0.65625, 0.90625]
labels = {'idle': '待機', 'move': '移動'}


def report():
    with (here / 'Loops.csv').open(encoding='utf8', newline='') as f:
        rows = list(csv.DictReader(f))
    need = set(product(labels, (160, 80), 'ABC', headings, phases, range(1, 4)))
    assert len(rows) == len(need) == 1152
    groups = defaultdict(list)
    lit = 0
    for r in rows:
        tag = r['clip']
        zoom = int(r['edge'])
        method = r['mode']
        d = r['heading']
        need.remove((tag, zoom, method, d, float(r['phase']), int(r['end_cycle'])))
        assert int(r['eyes_equal']) == 1
        if int(r['lit']):
            lit += 1
            assert d in ('E', 'SE', 'S', 'SW', 'W')
        alpha = int(r['abs_alpha']) * 100.0 / int(r['union_alpha'])
        intensity = int(r['abs_rgb']) / (3 * int(r['inner_pixels']))
        if method == 'A':
            assert alpha == intensity == 0.
        else:
            assert 0 < alpha <= 100. and 0 < intensity <= 255.
        groups[(tag, zoom, method)].append((alpha, intensity))
    assert not need and lit > 0
    print("""# 待機が一周しても、煙は流れているか

![南西の待機を0.40秒と2.96秒で比較。左2列は観察用、右2列は差を強調した表示](../Media/Loops.jpg)

**左から2列は同じ姿勢を1周の間隔で表示。** 立体の姿勢と表示位置を揃え、煙の流れだけに2.56秒を加えた。影と分離した粒子を切ったため、粒子が動いただけでは差が出ない。下の表の数値は160角と80角、上の図は見やすいように224角で描いた別の例。

- **金**　両時点で濃い部分の色が変わった。立体を同じ姿勢に保っても、流れに沿った色筋が移る。
- **赤と水色**　赤は前より濃くなった場所、水色は薄くなった場所。渦が伸びた側と引いた側を見分けられる。
- **暗い紫**　位置を示すための基準の影。左の2列には本体と目を表示した。右の2列は変化を見つけるための強調表示。

## 検査したこと

[描画と計測](Loops.gd)　・　[全計測値](Loops.csv)　・　[再集計](loops.py)　・　[操作と起動](README.md)

待機2.56秒と移動1.12秒。各8方向、3方式、2倍率、1周の15.625%、40.625%、65.625%、90.625%で比較した。4周分から1周目と2周目、2周目と3周目、3周目と4周目の3組を作った。1行あたり96組。

| 動作 | 枠 | 方式 | 濃さの変化 % | 芯の色の変化 / 255 |
|---|---:|---|---:|---:|""")
    for k, z, m in product(labels, (160, 80), 'ABC'):
        values = groups[k, z, m]
        assert len(values) == 96
        a, b = zip(*values)
        print(f'| {labels[k]} | {z} | {m} | {median(a):.2f} | {median(b):.2f} |')
    print(f"""
**目の検査**　同じ姿勢で目の層だけも再描画した。全1,152組の RGBA データが一致。このうち目の層に表示があったのは{lit:,}組。背を向けたときなど、表示されなかった組も区別して記録した。目を閉じる表情や体の動きに伴う位置変化は別の時刻に起きる。

**読み取り方**　A は同姿勢で同一。B と C は目を動かさずに体の濃さと表面の色が変わる。変化が大きいほど良いとは限らない。急な跳びは[方向転換の検査](Optics.md)も参照。検査結果は任意の長さの映像で周期が知覚されないことを保証しない。

## 算出方法

- 各240角の透明な区画に床位置を固定。目、床影、粒子を別にし、体だけの Godot の RGBA8 を測った。160角で縦横2画素ごと、80角は全画素。表示時計は同一姿勢のまま、シェーダーの経過時間だけを先に進めた。これは同じポーズに戻る前後の比較で、処理時間の計測とは独立している。
- 濃さは画素ごとのアルファの絶対差を合計し、各画素でどちらか大きい方のアルファの合計で割った百分率。色は両方でアルファ245以上の点に限り、透明描画面から読んだRGBの各チャンネルの絶対差を平均した。表はそれぞれ96組の中央値。
- 図の右2列は、左2列の本体から目を切り離して再描画した後の差。金色の強さはRGBの差の平均16、赤と水色はアルファ差68で上限。薄紫の基準は前後で大きい方のアルファに比例する。JPEGへの保存前の画素で計算している。""")


if __name__ == '__main__':
    report()
