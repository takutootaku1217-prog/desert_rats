"""Measure continuity of actual Godot layers independently of performance.

Run without options to verify the published captures and print a Markdown
report. Pass a new, full continuity.csv as the only argument after retesting.
Before.csv.gz covers just the turn section of the previous implementation.
"""
from pathlib import Path
from collections import defaultdict
from statistics import median
import gzip
import csv
import math
import sys

DIR = Path(__file__).resolve().parent


def probe(path, start):
    streams = defaultdict(list)
    with (gzip.open if path.suffix == '.gz' else open)(path, 'rt', encoding='utf8') as f:
        for r in csv.DictReader(f):
            s = int(r['sample'])
            slot = int(r['slot'])
            stream = streams[r['method'], slot]
            assert s == start + len(stream), (path, r)
            area = float(r['area'])
            x, y = float(r['dx']), float(r['dy'])
            diff, edge = float(r['change']), int(r['edge'])
            step = None
            if s > start and min(stream[-1]['area'], area) > 1000:
                step = math.hypot(x-stream[-1]['x'], y-stream[-1]['y'])
            if r['clip'] not in ('vanish', 'form'):
                assert area > 0, r
            if 660 <= s <= 668:
                assert area == 0, r
            stream.append(dict(id=s, slot=slot, x=x, y=y, area=area, shift=step,
                               diff=diff, edge=edge, clip=r['clip'], cue=r['handoff']))
    assert set(streams) == {(m, d) for m in 'ABC' for d in range(8)}
    assert all(len(a) == 1021-start for a in streams.values())
    return {m: [v for d in range(8) for v in streams[m, d]] for m in 'ABC'}


def window(data, a, b):
    v = [r for r in data if a <= r['id'] <= b and r['shift'] is not None]
    assert v
    maximum = max(v, key=lambda r:r['shift'])
    change = max(v, key=lambda r:r['diff'])
    return (len(v), median(r['shift'] for r in v), maximum['shift'],
            maximum['id'], change['diff'], change['id'])


def describe(p):
    ref = probe(DIR/'Before.csv.gz', 794)
    now = probe(p, 0)
    print('''# 旋回と動作のつながり

[測定方法](Continuity.gd)　[集計コード](optics.py)　[改修前の旋回](Before.csv.gz)　[改修後の全動作](After.csv.gz)

同じ時計で各方式を8方位から開始し、1/60秒ごとに透明な Godot の描画面を読み取った。1021時点 × 8方位 × 3方式で24,504件。床影を外し、目と煙片は含む。各個体は240角の区画に通常の160角枠を置いた。方向が違っても位置の基準は床ピン。これは動きを点検する試験で、PCが1秒に描画したフレーム数は別途[実測](Summary.md)した。

## 同じ瞬間に向きを変えたとき

従来は直前と目標の姿を直接混ぜた。改修後は目標までの短い弧をたどり、隣り合う姿を立体から得た変位表で近づける。8回の45°旋回を805～942、180°反転を943～975で集計。時点は0から数える。

| 動作 | 方式 | 版 | 区間数 | 重心移動の中央値 px | 最大 px | その時点 | 輪郭等の変化量の最大 | その時点 |
|---|---|---|---:|---:|---:|---:|---:|---:|''')
    for a, b, mark in ((805,942,'45°'),(943,975,'180°')):
        for key in 'ABC':
            for title, data in (('前',ref), ('後',now)):
                n, mid, peak, t, diff, gt = window(data[key], a, b)
                print(f'| {mark} | {key} | {title} | {n} | {mid:.3f} | {peak:.3f} | {t} | {diff:.5f} | {gt} |')
    print('''
3 pxごとにアルファを採取した。重心移動は前後のアルファ重心間の画面距離、変化量は各点のアルファ差の絶対値の和を前後2枚の平均アルファ総量で割った値。面積換算が前後とも1,000 px²超のときだけ移動と変化量を集計した。数値は移動する質量の目安で、輪郭の良さやちらつきそのものの点数ではない。意図した変形によっても増える。

## 現行版の全動作

| 方式 | 標本数 | 無色の標本 | 検出した区画端の最大アルファ 0–255 | 待機中の最大重心移動 px | 攻撃中の最大重心移動 px |
|---|---:|---:|---:|---:|---:|''')
    for key, v in now.items():
        _, _, idle, *_ = window(v, 1, 172)
        _, _, hit, *_ = window(v, 395, 504)
        empty = sum(r['area'] == 0 for r in v)
        edge = max(r['edge'] for r in v)
        print(f'| {key} | {len(v)} | {empty} | {edge} | {idle:.3f} | {hit:.3f} |')
    print('''
待機0、移動173、停止321、攻撃395、被弾505、消失568、再出現669、移動780、45°の切り替え805から15コマごとに8回、反転943、停止976。単発終了後は待機へ復帰し、消失は次の再出現まで空にする。全24系列で消失完了後の660～668は透明になり、消失・再出現以外の動作では体が消えなかった。区画端は3 px間隔の外周の検査で、全ピクセルの検査ではない。

[旋回の連続絵](../Media/Reversal.png) は C の942～963を3コマごとに採取。上から西、北、南西、南東を出発し、反対側へ向く。左から右へ約50 ms刻み。体の中心と一緒に尾が回り込む様子を確認できる。''')


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Use python3 without -O for the checks')
    describe(Path(sys.argv[1]) if len(sys.argv) > 1 else DIR/'After.csv.gz')
