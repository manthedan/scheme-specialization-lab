"""Run the offline transfer experiment from the repository root."""
import argparse
import hashlib
from pathlib import Path
import re
import secrets
import shlex
import shutil
from statistics import median
import subprocess
import sys

HERE = Path('challenges/transfer')
FIRST = HERE / 'first'
OUT = Path('out/transfer')
LOCK = 'frozen.sha256'
FILES = ['seed.txt', LOCK, 'train.scm', 'test.scm', 'train-results.scm', 'test-results.scm']
TIMES = ['train-timing.scm', 'test-timing.scm']


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def freeze():
    paths = {Path(x) for x in ['Makefile', 'experiments.ss', 'loom.ss', 'lab.ss',
                               'interpreter.scm', 'mix.scm', 'challenges/common.ss',
                               'test-transfer.ss']}
    paths.update(HERE.glob('*.py'))
    paths.update(HERE.glob('*.ss'))
    paths.add(HERE / 'PROTOCOL.md')
    paths.update(p for p in Path('lisp').rglob('*') if p.suffix in ('.ss', '.scm'))
    paths.update(Path('examples').glob('*.lisp'))
    return ''.join(f'{digest(p)}  {p}\n' for p in sorted(paths))


def rows(path):
    return [re.findall(r'"[^"]*"|[^()\s]+', line)
            for line in path.read_text().splitlines() if line.strip()]


def report(directory):
    cohort = rows(directory / 'test-results.scm')
    development = rows(directory / 'train-results.scm')
    timing = {int(i): tuple(map(int, rest)) for i, *rest in rows(directory / 'test-timing.scm')}
    lines = ['# Frozen transfer run', '',
             'Each input links to the exact Scheme source. A win requires an old compiler miss, '
             '46 correct comparisons, a checked certificate, cheaper execution at ten items '
             'and growth within 2.3× on every doubling in both sweeps.', '',
             '| Group | Programs | New wins | Old plans | Cheaper at 8 | Median work ratio at 10 |',
             '| --- | ---: | ---: | ---: | ---: | ---: |']
    for label, group in [('Development', development)] + [
        (k.title(), [r for r in cohort if r[1] == k])
        for k in ('extrema', 'totals', 'combined', 'stretch')] + [('Holdout', cohort)]:
        wins = [r for r in group if r[2] == 'win']
        old = sum(r[2] == 'existing' for r in group)
        short = sum(len(r) > 6 and int(r[5]) < int(r[3]) for r in group)
        ratios = [int(r[4]) / int(r[6]) if len(r) > 6 else 1 for r in group]
        lines.append(f'| {label} | {len(group)} | {len(wins)} | {old} | {short} | {median(ratios):.2f}× |')
    good = [r for r in cohort if r[2] == 'win']
    overhead = [timing[int(r[0])] for r in good]
    if good:
        lines.extend(['', 'The median above includes declines at 1×, representing execution of the original. '
                      f'Among wins alone the median was {median(int(r[4])/int(r[6]) for r in good):.2f}×.',
                      '', 'One local timing sample on the wins, in microseconds. '
                      f'Median discovery and emission took {median(t[0] for t in overhead):g}, '
                      f'median original execution took {median(t[1] for t in overhead):g}, '
                      f'and median generated execution took {median(t[2] for t in overhead):g}. '
                      f'Adding setup to execution was cheaper in {sum(a+c < b for a,b,c in overhead)} '
                      f'of {len(good)} wins. These timings are diagnostic and excluded from scoring.'])
    print('\n'.join(lines[4:]))
    for label, split, group in [('Holdout', 'test', cohort), ('Development', 'train', development)]:
        lines.extend(['', '## '+label, '',
                      '| Source | Group | Result | Slots | Original 8 | New 8 | Original 10 | New 10 | Ratio |',
                      '| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |'])
        for r in group:
            i, kind, outcome, b8, b10, *rest = r
            info = f'[{int(i):02d}]({split}.scm#L{int(i)+1}) | {kind} | {outcome}'
            if len(rest) > 1:
                a8, a10, slots = rest[:3]
                lines.append(f'| {info} | {slots} | {b8} | {a8} | {b10} | {a10} | {int(b10)/int(a10):.2f}× |')
            else:
                lines.append(f'| {info} · {rest[0].strip(chr(34))} | – | {b8} | – | {b10} | – | – |')
    (directory / 'SCORES.md').write_text('\n'.join(lines)+'\n')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['record', 'replay', 'fresh'])
    parser.add_argument('scheme')
    args = parser.parse_args()
    out = OUT if args.mode != 'fresh' else OUT / 'fresh'
    out.mkdir(parents=True, exist_ok=True)
    if args.mode == 'record' and FIRST.exists():
        sys.exit('The first run is immutable. Use make transfer or make transfer-fresh.')
    frozen = freeze()
    (out / LOCK).write_text(frozen)
    print('Compiler, generator and scoring manifest', digest(out / LOCK), flush=True)
    if args.mode == 'replay':
        if frozen != (FIRST / LOCK).read_text():
            sys.exit('Source differs from the frozen run. Use make transfer-fresh for new work.')
        seed = (FIRST / 'seed.txt').read_text().strip()
    else:
        seed = secrets.token_hex(16)
    (out / 'seed.txt').write_text(seed+'\n')
    if args.mode == 'record':
        FIRST.mkdir()
        for filename in (LOCK, 'seed.txt'):
            shutil.copyfile(out / filename, FIRST / filename)
    # No interactive decisions, model calls or retry loop after the draw.
    subprocess.run([sys.executable, str(HERE / 'generate.py'), str(out), '--test-seed', seed], check=True)
    if args.mode == 'record':
        for split in ('train', 'test'):
            shutil.copyfile(out / (split + '.scm'), FIRST / (split + '.scm'))
    for split in ('train', 'test'):
        subprocess.run([*shlex.split(args.scheme), '--script', str(HERE / 'score.ss'), split, str(out)],
                       check=True)
    if freeze() != frozen:
        sys.exit('Experiment sources changed during scoring.')
    report(out)
    if args.mode == 'record':
        for filename in FILES[4:]+TIMES+['SCORES.md']:
            shutil.copyfile(out / filename, FIRST / filename)
    elif args.mode == 'replay':
        for filename in FILES:
            if (out / filename).read_bytes() != (FIRST / filename).read_bytes():
                sys.exit('Replay differs in ' + filename)
        print('Exact replay of all sources, decisions and work counts.')


if __name__ == '__main__':
    main()
