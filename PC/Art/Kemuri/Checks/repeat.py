"""Replay or collect the full 24-launch Linux software-rendering study.

Explicit opt-in. No game or save data is used. All new work, including the
copied project and its Godot data directory, goes in a NEW output folder.
A normal --bench launch is enough for a quick comparison on another machine.
Use summarize.py to inspect the combined numbers. Requires Python 3.11+.
"""
from pathlib import Path
from argparse import ArgumentParser
import csv
import datetime
import gzip
import io
import json
import os
import shutil
import subprocess
import sys
import time

RUNS = ('floor idle lean move lean-move regular solo lean idle bare lean-move move '
        'floor idle lean solo regular lean idle move lean-move idle lean floor').split()
FLAGS = {
    'regular': ['--single-draws'], 'floor': ['--floor'], 'idle': [],
    'lean': ['--lean'], 'move': ['--move'], 'bare': ['--bare', '--ends'],
    'solo': ['--lean', '--single-draws'], 'lean-move': ['--move', '--lean'],
}
HERE = Path(__file__).resolve().parent
FIELDS = ('run', 'start_utc', 'elapsed_s', 'peak_kib', 'cpu_user', 'cpu_kernel', 'switches')


def make_data(godot, dest):
    if sys.platform != 'linux' or not os.getenv('DISPLAY'):
        raise SystemExit('The full lab replay requires Linux and a visible X11 display.')
    binary = shutil.which(godot)
    if not binary:
        raise SystemExit('Set --godot to the Godot 4.7.2 executable.')
    lab = dest / 'Lab'
    shutil.copytree(HERE.parent/'Lab', lab, ignore=shutil.ignore_patterns('.godot'))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE='1', LP_NUM_THREADS='4',
               XDG_DATA_HOME=str(dest / 'data'), XDG_CACHE_HOME=str(dest / 'cache'),
               XDG_CONFIG_HOME=str(dest / 'config'))
    output = dest / 'data' / 'hakobune-31-isolated-lab' / 'Inspection'
    with (dest/'import.log').open('wb') as log:
        subprocess.run([binary, '--headless', '--path', str(lab), '--import'],
                       stdout=log, stderr=subprocess.STDOUT, env=env, check=True)
    raw = dest / 'raw'
    raw.mkdir()
    with (raw/'jobs.csv').open('w', encoding='utf8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(FIELDS)
        for i, task in enumerate(RUNS):
            run = raw / f'{i:02}-{task}'
            run.mkdir()
            flags = FLAGS[task]
            prefix = task.replace('solo','lean')+'-' if task not in ('idle','regular') else ''
            print(datetime.datetime.now(datetime.UTC), run.name, flush=True)
            start = time.time_ns()
            with (run/'run.log').open('wb') as log:
                proc = subprocess.Popen([binary, '--path', str(lab), '--display-driver', 'x11',
                    '--audio-driver', 'Dummy', '--rendering-method', 'gl_compatibility',
                    '--', '--bench', *flags], env=env, stdout=log, stderr=subprocess.STDOUT)
                _, rc, r = os.wait4(proc.pid, 0)
                proc.returncode = os.waitstatus_to_exitcode(rc)
            end = time.time_ns()
            assert proc.returncode == 0, run
            for file in ('bench.csv','timings.csv','machine.json'):
                path = output / (prefix + file)
                assert path.stat().st_mtime_ns > start-3_000_000_000
                shutil.copy2(path, run/file)
            w.writerow([run.name, datetime.datetime.fromtimestamp(start*1e-9,datetime.UTC).isoformat(),
                        (end-start)/1e9, r.ru_maxrss, r.ru_utime, r.ru_stime, ' '.join(flags)])
            f.flush()
    return raw


def table(path):
    with path.open(encoding='utf8', newline='') as stream:
        return list(csv.DictReader(stream))


def serialize(rows):
    stream = io.StringIO()
    w = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
    return stream.getvalue().encode()


def collect(raw, dest):
    runs = table(raw/'jobs.csv')
    assert [r['run'] for r in runs] == [f'{i:02}-{t}' for i,t in enumerate(RUNS)]
    samples, data, devices = [], [], []
    for record in runs:
        name = record['run']
        run = raw/name
        machine = json.loads((run/'machine.json').read_text('utf8'))
        assert not machine['quick'] and machine['resolution'] == [1280,720]
        assert 'llvmpipe' in machine['adapter'] and machine['os'] == 'Linux'
        assert machine['engine'].startswith('4.7.2')
        machine['run'] = name
        devices.append(machine)
        log = (run/'run.log').read_text('utf8')
        assert '0 failures' in log and 'ERROR' not in log, run
        record['result'] = next(s for s in log.splitlines() if s.startswith('31-RESULT'))
        batch, frames = table(run/'bench.csv'), table(run/'timings.csv')
        by_case = {}
        def key(x):
            return (x['method'], x['count'], x['zoom'])
        for frame in frames:
            by_case.setdefault(key(frame), []).append(frame)
        assert len(by_case) == len(batch)
        for m in batch:
            hits = by_case.pop(key(m))
            n = len(hits)
            assert n == int(m['n']) and m['read_delta'] == '0'
            if m['method'] == 'B' and int(m['count']) > 1:
                assert int(m['sheet_bytes']) == 1114112
            slow = sum(60*int(r['usec']) > 1000000 for r in hits)
            m['slow_pct'] = f'{100*slow/n:.3f}'
        samples.extend(dict(run=name,**x) for x in frames)
        data.extend(dict(run=name,**x) for x in batch)
    assert len(runs) == 24 and len(data) == 327
    (dest/'Runs.csv').write_bytes(serialize(runs))
    (dest/'Performance.csv').write_bytes(serialize(data))
    (dest/'Samples.csv.gz').write_bytes(gzip.compress(serialize(samples), compresslevel=8, mtime=0))
    (dest/'Machines.json').write_text(json.dumps(devices, indent=1, ensure_ascii=False)+'\n', encoding='utf8')
    shutil.copy2(HERE/'summarize.py', dest/'summarize.py')
    with (dest/'Summary.md').open('wb') as out:
        subprocess.run([sys.executable, str(dest/'summarize.py')], stdout=out, check=True)
    print(len(runs), 'launches,', len(data), 'cases,', len(samples), 'samples in', dest)


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Run without -O to enable validation.')
    ap = ArgumentParser(description=__doc__)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument('--run', action='store_true', help='Run 24 launches, then collect.')
    mode.add_argument('--collect', type=Path, metavar='RAW', help='Read raw/ from a completed series.')
    ap.add_argument('--out', type=Path, required=True, help='A new directory outside the lab.')
    ap.add_argument('--godot', default='godot')
    args = ap.parse_args()
    target = args.out.resolve()
    if target.is_relative_to(HERE.parent):
        raise SystemExit('Choose a target outside the lab directory.')
    target.mkdir(parents=True, exist_ok=False)
    source = make_data(args.godot, target) if args.run else args.collect
    collect(source, target)
