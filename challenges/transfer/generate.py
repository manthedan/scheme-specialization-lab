"""Generate plain Scheme choice programs. No compiler or oracle imports."""
import argparse
import hashlib
import random
import re
from pathlib import Path


def form(op, *args):
    return '(' + ' '.join(map(str, (op, *args))) + ')'


def program(rand, group):
    # An item is processed in either of two ways. Evaluate the resulting
    # register histories by their best, worst, or total terminal score.
    pick = rand.choice
    stress = group == 'stretch'
    total = group == 'totals'
    controlled = group in ('totals', 'combined') or (stress and pick([True, False]))
    modes = pick([2, 3]) if controlled else 1
    names = ['a', 'b', 'c'][:pick([2, 3])]
    if group == 'combined':
        names = ['a', 'b']  # isolate transfer to unseen combinations
    op = '+' if total else pick(['max', 'min'])
    variant = pick(['product', 'shear', 'rotation', 'cross']) if stress else 'ordinary'
    worker = pick(['walk', 'choose', 'score', 'play'])
    state = ['phase'] if controlled else []
    start = [rand.randint(-3, 3) for _ in names]

    def select(generator):
        arms = [generator(i) for i in range(modes)]
        term = arms[-1]
        for i in reversed(range(modes - 1)):
            term = form('if', form('=', 'phase', i), arms[i], term)
        return term

    def value(i):
        u, v = rand.sample(names, 2)
        if total or variant == 'product':
            base = pick([form('*', u, v), form('*', u, u), form('*', u, form('-', u, v))])
        else:
            base = pick([u, form('-', u, v), form('+', u, v)])
        return form('+', base, rand.randint(-3, 3)) if rand.random() < .4 else base

    def move(i, side):
        # Random simultaneous assignments. Occasionally send two
        # distinct source registers to a common linear combination.
        order = rand.sample(names, len(names))
        scale = pick([-2, -1, 1, 1, 2])
        updates = []
        for j, var in enumerate(order):
            x = form('*', scale, var) if scale != 1 else var
            if (total and rand.random() < .45) or (variant == 'shear' and j == 0 and side):
                x = form(pick(['+', '-']), x, order[(j+1) % len(names)])
            if variant == 'cross' and j == 0:
                x = form('*', var, order[-1])
            if variant != 'rotation' or side == 0:
                offset = pick(['v', 'v', form('*', 'v', 'v'), form('+', 'v', rand.randint(-3, 3))])
                x = form(pick(['+', '-']), x, offset)
            updates.append(x)
        cursor = []
        if controlled:
            cursor = [((i + 1) % modes) if side else rand.randrange(modes)]
        return form(worker, 'tail', *cursor, *updates)

    def action(i):
        first, second = move(i, 0), move(i, 1)
        while second == first:
            second = move(i, 1)
        arm = form(op, first, second)
        if rand.random() < .38:
            test = form(pick(['<', '=']), 'v', rand.randint(-2, 2))
            arm = form('if', test, form(op, move(i, 0), move(i, 1)), arm)
        return arm

    goal, step = select(value), select(action)
    live = form('let*', '((v (car xs)) (tail (cdr xs)))', step)
    body = pick([form('if', '(null? xs)', goal, live), form('if', '(pair? xs)', live, goal)])
    args = state + names
    initial = ([0] if controlled else []) + start
    return form('begin', form('define', form(worker, 'xs', *args), body),
                form('define', '(solve data)', form(worker, 'data', *initial)))


def shape(text):
    # Do not count changes only to literal constants or procedure names.
    return re.sub(r'\b(walk|choose|play|score)\b', 'f', re.sub(r'-?\d+', '_', text))


def cohort(seed, groups, count, seen):
    rng = random.Random(seed)
    for group in groups:
        for _ in range(count):
            while True:
                src = program(rng, group)
                if shape(src) not in seen:
                    seen.add(shape(src))
                    yield group, src
                    break


def write(rows, path):
    data = '(\n' + ''.join(f'({group} {src})\n' for group, src in rows) + ')\n'
    path.write_text(data)
    print(path.name, hashlib.sha256(data.encode()).hexdigest())


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('directory', type=Path)
    parser.add_argument('--test-seed', help='only supply after freezing the compiler')
    args = parser.parse_args()
    args.directory.mkdir(parents=True, exist_ok=True)
    seen = set()
    train = list(cohort(2080, ['extrema', 'totals'], 10, seen))
    write(train, args.directory / 'train.scm')
    if args.test_seed:
        groups = ['extrema', 'totals', 'combined', 'stretch']
        write(cohort(args.test_seed, groups, 20, seen), args.directory / 'test.scm')
