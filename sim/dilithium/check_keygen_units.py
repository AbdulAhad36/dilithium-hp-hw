"""Prepare and compare packed KeyGen module fixtures."""

import argparse
import hashlib
from pathlib import Path
import random
import shutil
import sys

HERE = Path(__file__).resolve().parent
FIXTURES = HERE / 'results/timing_focus/bank_unit/sim/dilithium'
sys.path.insert(0, str(HERE.parents[1] / 'FIPS204_NTT'))
from ntt_vectors import Q, direct_forward, direct_inverse, pointwise


def words(values):
    return ' '.join(f'{v:06x}' for v in values) + '\n'


def write_ntt_fixtures(directory, cases):
    inputs, answers = [], []
    for serial, (operation, a, b, c, result) in enumerate(cases):
        inputs.append(f'{serial} {operation}\n' + words(a) + words(b) + words(c))
        answers.append(f'{serial}\n' + words(result))
    token = hashlib.sha256(''.join(inputs + answers).encode('ascii')).hexdigest()
    header = f'{token} {len(cases)}\n'
    (directory / 'ntt_inputs.txt').write_text(header + ''.join(inputs), encoding='ascii')
    (directory / 'ntt_expected.txt').write_text(header + ''.join(answers), encoding='ascii')


def prepare_boundaries(directory):
    """KG-A11 uses direct polynomial evaluation, independent of the RTL NTT."""
    rng = random.Random(0xA11)
    zero = [0] * 256
    cases = []
    for operation in range(5):
        # Pre-NTT accepts compact signed inputs. Other operations use the full field.
        bound = 9 if operation == 3 else Q
        offset = 4 if operation == 3 else 0
        polynomials = (
            zero,
            [1] + [0] * 255,
            [0] * 255 + [1],
            [Q - 1] * 256,
            [1 if i % 2 == 0 else Q - 1 for i in range(256)],
            [(rng.randrange(bound) - offset) % Q for _ in range(256)],
        )
        for a in polynomials:
            b = [rng.randrange(Q) for _ in range(256)]
            c = [rng.randrange(Q) for _ in range(256)] if operation == 4 else zero
            if operation in (0, 3):
                result = direct_forward(a)
            elif operation == 1:
                result = direct_inverse(a)
            else:
                result = [(v + acc) % Q for v, acc in zip(pointwise(a, b), c, strict=True)]
            cases.append((operation, a, b, c, result))
    write_ntt_fixtures(directory, cases)


def prepare_regroup_expansion(directory):
    """KG-A10 checks Pre-NTT of the exact signed polynomials sent to the sampler."""
    cases = []
    zero = [0] * 256
    for eta in (2, 4):
        span = 2 * eta + 1
        for rotation in range(span):
            values = [(eta - (index + rotation) % span) % Q for index in range(256)]
            cases.append((3, values, zero, zero, direct_forward(values)))
    write_ntt_fixtures(directory, cases)


def compare(directory, file_stem, captures):
    """Check IDs, counts, order, values, and absence of trailing records."""
    expected = (directory / f'{file_stem}_expected.txt').read_text().split()
    for capture in captures:
        actual = (directory / capture).read_text().split()
        if len(actual) != len(expected):
            raise ValueError(f'{capture}: got {len(actual)} fields, expected {len(expected)}')
        for index, (want, got) in enumerate(zip(expected, actual, strict=True)):
            if want.lower() != got.lower():
                raise ValueError(f'{capture}: field {index}, expected {want}, got {got}')
    return int(expected[1])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('prepare', 'compare'))
    parser.add_argument('suite', choices=('KG-A07', 'KG-A10', 'KG-A11', 'KG-A17', 'KG-M06'))
    parser.add_argument('directory', type=Path)
    args = parser.parse_args()
    if args.action == 'prepare':
        if args.suite == 'KG-A11':
            prepare_boundaries(args.directory)
        elif args.suite == 'KG-A10':
            prepare_regroup_expansion(args.directory)
        else:
            stem = 'writer_mixed' if args.suite == 'KG-A07' else 'ntt'
            for suffix in ('inputs', 'expected'):
                name = f'{stem}_{suffix}.txt'
                shutil.copyfile(FIXTURES / name, args.directory / name)
    elif args.suite == 'KG-A07':
        count = compare(args.directory, 'writer_mixed',
                        ('writer_mixed_same_outputs.txt', 'writer_mixed_different_outputs.txt'))
        print(f'KG-A07 PASS   {count} exact RAM readbacks in each bank configuration')
    else:
        count = compare(args.directory, 'ntt', ('ntt_dma_outputs.txt',))
        print(f'{args.suite} reference PASS   {count} NTT results, {256 * count} exact coefficients')


if __name__ == '__main__':
    main()
