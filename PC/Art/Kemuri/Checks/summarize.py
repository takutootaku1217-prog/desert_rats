"""Review the published measurements offline. No external dependencies.
Run python3 summarize.py > a-new-file.md in a COPY of Checks/.
"""
from pathlib import Path
import gzip, math, statistics, csv, json
here=Path(__file__).resolve().parent
def read(name):
    with (here/name).open(encoding="utf8") as f:
        return list(csv.DictReader(f))
runs=read('Runs.csv')
data=read('Performance.csv')
def select(case,method=None,count=None,z=None):
    return [v for v in data if v['run'].split('-',1)[1]==case and
        (method is None or v['method']==method) and
        (count is None or int(v['count'])==count) and
        (z is None or float(v['zoom'])==z)]
def series(rows,tag):return [float(v[tag]) for v in rows]
def med(rows,tag):return statistics.median(series(rows,tag))
def fps(rows):return med(rows,'FPS')
def bounds(rows):
    ns=series(rows,'FPS')
    return f'{min(ns):.1f}–{max(ns):.1f}'
def bucket(motion,m,z,n):
    if m=='K':key='lean-move' if motion else 'lean'
    else:key='move' if motion else 'idle'
    return select(key,m,n,z)
def line(row):
    return '| '+' | '.join(map(str,row))+' |'
def headline(headers):
    print(line(headers))
    print(line([':--']+['--:']*(len(headers)-1)))
def validate():
    # Re-evaluate elapsed time and tail latency from individual on-screen intervals.
    keys=['run','method','count','zoom']
    frame_sets={}
    with gzip.open(here/'Samples.csv.gz','rt',encoding='utf8') as f:
        for v in csv.DictReader(f):
            k=tuple(v[key] for key in keys)
            frame_sets.setdefault(k,[]).append(v)
    assert len(data)==len(frame_sets)
    for v in data:
        k=tuple(v[key] for key in keys)
        samples=frame_sets[k]
        n=len(samples)
        intervals=sorted(int(s['usec']) for s in samples)
        assert [int(s['index']) for s in samples]==list(range(n))
        assert n>=100 and int(v['n'])==n and sum(intervals)>=2400000
        assert abs(n*1e6/sum(intervals)-float(v['FPS']))<.001
        assert abs(statistics.median(intervals)/1000.-float(v['p50_ms']))<.0002
        for p in (95,99):
            assert abs(intervals[math.ceil(n*p/100.)-1]/1000.-float(v[f'p{p}_ms']))<.0002
        assert abs(sum(t*60>1000000 for t in intervals)*100/n-float(v['slow_pct']))<.001
        assert int(v['read_delta'])==0
        assert abs(sum(int(s['draws']) for s in samples)/n-float(v['draws']))<.006
    machines=json.loads((here/'Machines.json').read_text(encoding='utf8'))
    assert {j['run'] for j in runs}=={h['run'] for h in machines}=={x['run'] for x in data}
    assert all(not h['quick'] and h['resolution']==[1280,720] and h['warmup']==27 for h in machines)
    assert all('0 failures' in job['result'] for job in runs)
    return sum(len(v) for v in frame_sets.values())
def show():
    samples=validate()
    print('# 描画試験の集計\n')
    print(f'Linux・Godot 4.7.2・1280×720・llvmpipe ソフトウェア描画。{len(runs)}回の起動、{len(data)}条件分、計{samples:,}フレーム。全区間で計測中のシート追加読込は0件。')
    print('\n[計測手順と限界](README.md)　[各条件の数値](Performance.csv)　[毎フレームの記録](Samples.csv.gz)　[機器](Machines.json)　[起動履歴](Runs.csv)\n')
    print('待機は各5回の中央値。範囲は最低・最高。p95 は各試行で遅い側の5%との境界を求め、その中央値を掲載。フレーム時間は ms。超過% は60 FPSの予算（1/60秒）を超えたフレームの割合。描画は1フレームの総呼び出し数。K は軽量設定の C。')
    for z in [1.,.5]:
        print('\n## 待機　'+('等倍' if z==1. else '0.5倍')+'\n')
        headline(['方式','体数','FPS','範囲','平均ms','p95','超過%','描画','粒子','シートMiB','総テクスチャMiB'])
        for style in 'ABCK':
            for count in (1,10,30,60):
                v=bucket(False,style,z,count)
                assert len(v)==5
                a=lambda k:med(v,k)
                print(line([style,count,f'{fps(v):.1f}',bounds(v),f"{a('mean_ms'):.2f}",f"{a('p95_ms'):.2f}",f"{a('slow_pct'):.1f}",int(a('draws')),int(a('puffs')),f"{a('sheet_bytes')/2**20:.2f}",f"{a('textures_bytes')/2**20:.2f}"]))
    print('\n## 移動　姿勢を変えながら同じ位置で再生\n')
    print('各3回の中央値。各欄は FPS ／ p95 ms ／ 超過%。全画面を横切る移動と方向転換は別の野外映像で確認できる。\n')
    headline(['倍率','体数','A','B','C','K'])
    for z in [1.,.5]:
        for count in (1,10,30,60):
            row=[f'{z:g}×',count]
            for m in 'ABCK':
                a=bucket(True,m,z,count)
                assert len(a)==3
                row.append(f"{fps(a):.1f} ／ {med(a,'p95_ms'):.2f} ／ {med(a,'slow_pct'):.1f}%")
            print(line(row))
    print('\n## 60体のまとめ描き\n')
    print('同じビルドで I を切り替えた条件。個別描画は各2回、まとめ描きは各5回の中央値。別の時刻の測定であり、FPS差のすべてを切り替えの効果と断定できない。\n')
    headline(['方式','倍率','個別FPS','まとめFPS','個別描画','まとめ描画','個別p95','まとめp95'])
    for m in 'ABCK':
        for z in [1.,.5]:
            a=select('solo' if m=='K' else 'regular',m,60,z)
            assert len(a)==2
            b=bucket(False,m,z,60)
            print(line([m,f'{z:g}×',f'{fps(a):.1f}',f'{fps(b):.1f}',int(med(a,'draws')),int(med(b,'draws')),f"{med(a,'p95_ms'):.1f}",f"{med(b,'p95_ms'):.1f}"]))
    print('\n## 周辺の条件\n')
    floor=select('floor')
    print('- 同じ背景1枚だけで、開始・中盤・終了時は '+'、'.join(f"{x} FPS" for x in (round(n,1) for n in series(floor,"FPS")))+ '。各1回。')
    print('- 描画タイマーを切った等倍の補足試験は、'+'、'.join(f"{a['method']} {a['count']}体が {float(a['FPS']):.1f} FPS" for a in select('bare'))+'。各1回。')
    print(f"- {len(runs)}プロセスの最大 RSS は {max(int(r['peak_kib']) for r in runs)/1024.:.1f} MiB。Godot の静的メモリ報告上限は {max(int(r['alloc_bytes']) for r in data)/2**20:.1f} MiB。両者は定義が異なる。")
    print('- スプライトのメモリは直接保持した展開後シートの概算。総テクスチャはエンジン報告で、背景、画面、制御用テーブル等を含む。再生中の実メモリには一時バッファー等も加わる。')
    print('- 記録の render_cpu_ms と render_gpu_ms は Godot のビューポート計測値。今回は llvmpipe を使い、同じ CPU 上で処理が重なる。二つを合計せず、実機のGPU時間にも換算しない。')
if __name__=='__main__':show()
