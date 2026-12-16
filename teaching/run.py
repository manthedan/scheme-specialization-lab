"""Fixed-split, local teaching experiment. Each Scheme call starts fresh."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path('teaching')
FIRST = ROOT / 'first'
OUT = Path('out/teaching')
ARMS = ['library', 'empty', 'without-1', 'without-2', 'without-3', 'direct']
FILES = ['library.scm', 'proposals.scm', 'without-1.scm', 'without-2.scm', 'without-3.scm']
for split in ('train', 'test'):
    FILES.append(split + '.scm')
    for arm in ARMS:
        FILES.extend([f'{split}-{arm}.scm', f'{split}-{arm}-counts.scm'])
    FILES.append(f'{split}-library-code.scm')


def invoke(program, *args):
    subprocess.run(['make', '-s', '-f', 'teaching/Makefile', 'invoke-teaching',
                    'PROGRAM=' + program, 'ARGS=' + ' '.join(args)], check=True)


def manifest():
    files = {p for p in ROOT.iterdir() if p.is_file()}
    files.update(Path('challenges/arena').glob('*.scm'))
    files.update(Path('challenges').glob('*baseline.scm'))
    files.update(Path('challenges').glob('*.ss'))
    files.add(Path('challenges/transfer/first/frozen.sha256'))
    return ''.join(f'{hashlib.sha256(p.read_bytes()).hexdigest()}  {p}\n' for p in sorted(files))


def checks():
    for file in ('teaching/split.sha256', 'challenges/transfer/first/frozen.sha256'):
        subprocess.run(['sha256sum', '-c', '--quiet', file], check=True)


def run(mode):
    if mode not in ('train', 'record', 'replay'):
        raise SystemExit('Use train, record, or replay')
    OUT.mkdir(parents=True, exist_ok=True)
    frozen = manifest()
    if mode == 'record':
        FIRST.mkdir(exist_ok=False)
        (FIRST / 'frozen.sha256').write_text(frozen)
    if mode == 'replay' and frozen != (FIRST / 'frozen.sha256').read_text():
        raise SystemExit('Source changed since the recorded trial')
    invoke('split')
    checks()
    invoke('teach')
    invoke('checks')
    for phase in (['train'] if mode == 'train' else ['train', 'test']):
        for arm in ARMS:
            invoke('score', phase, arm)
        invoke('audit', phase)
    checks()
    if frozen != manifest():
        raise SystemExit('Experiment changed during the run')
    if mode == 'record':
        for name in FILES:
            shutil.copyfile(OUT / name, FIRST / name)
    if mode == 'replay':
        for name in FILES:
            if (OUT / name).read_bytes() != (FIRST / name).read_bytes():
                raise SystemExit('Different result for ' + name)
        print('Exact replay of the learned rules, proposal trace, all scores and emitted programs.')


if __name__ == '__main__':
    run(sys.argv[1])
