#!/usr/bin/env python3
"""Run the local C golden model with explicit inputs and readable traces."""
import argparse
import hashlib
import json
import os
import random
import re
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
MODEL = HERE.parent
REF = MODEL / 'ref'
REPO = MODEL.parent
BUILD = HERE / 'build'
LEVELS = {2: 'ML-DSA-44', 3: 'ML-DSA-65', 5: 'ML-DSA-87'}
SIZES = {2: (1312, 2560, 2420), 3: (1952, 4032, 3309), 5: (2592, 4896, 4627)}
SOURCES = ['packing.c', 'polyvec.c', 'poly.c', 'ntt.c', 'reduce.c',
           'rounding.c', 'fips202.c', 'symmetric-shake.c']
NIST_NAMES = {'keygen': 'ML-DSA-keyGen-FIPS204', 'sign': 'ML-DSA-sigGen-FIPS204',
              'verify': 'ML-DSA-sigVer-FIPS204'}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')


def traced_source():
    """Insert observation-only calls in a GENERATED copy, with exact anchor guards."""
    text = (REF / 'sign.c').read_text()

    def after(anchor, code, count=1):
        nonlocal text
        if text.count(anchor) != count:
            raise ValueError(f'Reference changed: trace anchor count for {anchor!r}')
        text = text.replace(anchor, anchor + '\n' + code)

    after('key = rhoprime + CRHBYTES;',
          '  trace_bytes("rho",rho,SEEDBYTES);\n  trace_bytes("rhoprime",rhoprime,CRHBYTES);\n  trace_bytes("key",key,SEEDBYTES);')
    after('polyvec_matrix_expand(mat, rho);', '  trace_matrix(mat);', 3)
    after('polyveck_uniform_eta(&s2, rhoprime, L);',
          '  trace_polys("s1",s1.vec,L);\n  trace_polys("s2",s2.vec,K);')
    after('polyvecl_ntt(&s1hat);', '  trace_polys("s1_hat",s1hat.vec,L);')
    anchor = 'polyveck_power2round(&t1, &t0, &t1);'
    after(anchor, '  trace_polys("t1",t1.vec,K);\n  trace_polys("t0",t0.vec,K);')
    text = text.replace(anchor, 'trace_polys("t",t1.vec,K);\n  ' + anchor)
    after('unpack_sk(rho, tr, key, &t0, &s1, &s2, sk);',
          '  trace_bytes("rho",rho,SEEDBYTES);\n  trace_polys("s1",s1.vec,L);\n  trace_polys("s2",s2.vec,K);\n  trace_polys("t0",t0.vec,K);')
    after('shake256_squeeze(mu, CRHBYTES, &state);', '  trace_bytes("mu",mu,CRHBYTES);', 2)
    after('shake256_squeeze(rhoprime, CRHBYTES, &state);', '  trace_bytes("rhoprime",rhoprime,CRHBYTES);')
    after('polyvecl_uniform_gamma1(&y, rhoprime, nonce++);',
          '  trace_attempt();\n  trace_polys("y",y.vec,L);')
    after('polyvecl_ntt(&z);', '  trace_polys("z_hat",z.vec,L);', 2)
    anchor = 'polyveck_decompose(&w1, &w0, &w1);'
    after(anchor, '  trace_polys("w1",w1.vec,K);\n  trace_polys("w0",w0.vec,K);')
    text = text.replace(anchor, 'trace_polys("w",w1.vec,K);\n  ' + anchor)
    after('poly_challenge(&cp, sig);',
          '  trace_bytes("c_tilde",sig,CTILDEBYTES);\n  trace_polys("c",&cp,1);')
    after('poly_challenge(&cp, c);', '  trace_polys("c",&cp,1);')
    for expr, reason in [('polyvecl_chknorm(&z, GAMMA1 - BETA)', 'z norm'),
                         ('polyveck_chknorm(&w0, GAMMA2 - BETA)', 'w0-cs2 norm'),
                         ('polyveck_chknorm(&h, GAMMA2)', 'ct0 norm'),
                         ('n > OMEGA', 'hint weight')]:
        old = f'if({expr})\n    goto rej;'
        if text.count(old) != 1:
            raise ValueError('Reference rejection anchor changed: ' + expr)
        text = text.replace(old, f'if({expr}) {{ trace_reject("{reason}"); goto rej; }}')
    after('pack_sig(sig, sig, &z, &h);',
          '  if(trace_file) fputs("ACCEPTED ATTEMPT\\n",trace_file);\n  trace_polys("z",z.vec,L);\n  trace_polys("hint",h.vec,K);')
    after('unpack_pk(rho, &t1, pk);',
          '  trace_bytes("rho",rho,SEEDBYTES);\n  trace_polys("t1",t1.vec,K);')
    after('polyveck_use_hint(&w1, &w1, &h);',
          '  trace_polys("hint",h.vec,K);\n  trace_polys("w1_recovered",w1.vec,K);')
    after('shake256_squeeze(c2, CTILDEBYTES, &state);',
          '  trace_bytes("c_tilde_received",c,CTILDEBYTES);\n  trace_bytes("c_tilde_recomputed",c2,CTILDEBYTES);')
    return text


def compiler():
    candidate = os.environ.get('CC', 'gcc')
    path = shutil.which(candidate)
    if not path:
        raise ValueError('gcc was not found. Put GCC on PATH, or set CC to its executable path.')
    return str(Path(path).resolve())


def build(level, trace):
    BUILD.mkdir(exist_ok=True)
    cc = compiler()
    version = subprocess.run([cc, '--version'], check=True, capture_output=True, text=True).stdout
    files = sorted(list(REF.glob('*.h')) + [REF / 'sign.c'] + [REF / x for x in SOURCES])
    files += [HERE / 'bridge.c', Path(__file__)]
    hashes = {str(p.relative_to(MODEL)): digest(p) for p in files}
    spec = {'compiler': cc, 'version': version, 'level': level, 'trace': trace, 'sources': hashes}
    stamp = hashlib.sha256(json.dumps(spec, sort_keys=True).encode()).hexdigest()
    suffix = '.exe' if os.name == 'nt' else ''
    exe = BUILD / f'golden_{level}{"_trace" if trace else ""}{suffix}'
    manifest = exe.with_suffix('.build.json')
    if exe.exists() and manifest.exists():
        saved = read_json(manifest)
        if saved.get('stamp') == stamp and saved.get('binary_sha256') == digest(exe):
            return exe, saved
    if trace:
        (BUILD / 'sign_trace.inc').write_text(traced_source(), encoding='utf-8')
    command = [cc, '-std=c99', '-O2', '-Wall', '-Wextra', f'-DDILITHIUM_MODE={level}',
               '-I', str(REF), '-I', str(BUILD)]
    if trace:
        command.append('-DGOLDEN_TRACE')
    command += [str(HERE / 'bridge.c')] + [str(REF / x) for x in SOURCES] + ['-o', str(exe)]
    run = subprocess.run(command, capture_output=True, text=True)
    if run.returncode:
        raise ValueError('C build failed:\n' + run.stdout + run.stderr)
    saved = dict(spec, stamp=stamp, binary_sha256=digest(exe), command=command,
                 generated_trace_sha256=digest(BUILD / 'sign_trace.inc') if trace else None)
    write_json(manifest, saved)
    print(f'Built level {level}' + (' with trace' if trace else ''))
    return exe, saved


def hex_bytes(value, name):
    if not isinstance(value, str):
        raise ValueError(f'{name} must be a hex string')
    try:
        return bytes.fromhex(value)
    except ValueError as e:
        raise ValueError(f'{name}: invalid hex') from e


def normalize(case):
    level = int(case['level'])
    if level not in LEVELS:
        raise ValueError('level must be 2, 3 or 5')
    op = case['operation'].lower()
    if op not in ('keygen', 'sign', 'verify', 'roundtrip'):
        raise ValueError('operation must be keygen, sign, verify or roundtrip')
    result = dict(case, level=level, operation=op)
    for key in ['seed', 'rnd', 'sk', 'pk', 'signature', 'message', 'context']:
        if key in result:
            result[key] = hex_bytes(result[key], key).hex()
    for key, length in [('seed', 32), ('rnd', 32), ('sk', SIZES[level][1]), ('pk', SIZES[level][0])]:
        if key in result and len(bytes.fromhex(result[key])) != length:
            raise ValueError(f'{key} must contain {length} bytes for level {level}')
    if len(bytes.fromhex(result.get('context', ''))) > 255:
        raise ValueError('context exceeds 255 bytes')
    if result.get('interface', 'external') not in ('external', 'internal'):
        raise ValueError('interface must be external or internal')
    if result.get('interface') == 'internal' and result.get('context'):
        raise ValueError('Internal message interface has no context; supply already formatted message')
    if op in ('keygen', 'roundtrip') and 'seed' not in result:
        raise ValueError('KeyGen requires an explicit 32-byte seed')
    if op in ('sign', 'roundtrip'):
        if 'rnd' not in result:
            raise ValueError('Signing requires rnd: use 32 zero bytes for deterministic signing')
        if op == 'sign' and 'sk' not in result:
            raise ValueError('Signing requires sk')
    if op == 'verify' and not all(k in result for k in ('pk', 'signature')):
        raise ValueError('Verify requires pk and signature')
    if op in ('sign', 'verify', 'roundtrip') and 'message' not in result:
        raise ValueError('Supply message explicitly; an empty string means an empty message')
    return result


def call_c(case, op, trace_path, manifest_cache):
    level = case['level']
    key = (level, trace_path is not None)
    if key not in manifest_cache:
        manifest_cache[key] = build(*key)
    exe, _ = manifest_cache[key]
    ctx = bytes.fromhex(case.get('context', ''))
    prefix = b'' if case.get('interface') == 'internal' else bytes([0, len(ctx)]) + ctx
    fields = [case.get(k, '') for k in ('seed', 'rnd', 'sk', 'pk', 'signature', 'message')]
    fields.append(prefix.hex())
    payload = '\n'.join(x or '-' for x in fields) + '\n'
    run = subprocess.run([str(exe), op, str(trace_path) if trace_path else '-'],
                         input=payload, capture_output=True, text=True, timeout=60)
    if run.returncode:
        raise ValueError(f'{op} C adapter failed ({run.returncode}): {run.stderr}')
    output = {}
    for line in run.stdout.splitlines():
        k, v = line.split(' = ', 1)
        output[k] = (v == 'true') if k == 'valid' else v
    return output


def differences(actual, expected):
    checks = []
    for field, wanted in expected.items():
        got = actual.get(field)
        if isinstance(wanted, bool):
            ok = type(got) is bool and got == wanted
            detail = f'actual={got}, expected={wanted}'
        else:
            a = hex_bytes(got, field) if got is not None else b''
            b = hex_bytes(wanted, field)
            ok = got is not None and a == b
            offset = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
            detail = f'{len(a)}/{len(b)} bytes'
            if not ok:
                av = f'{a[offset]:02x}' if offset < len(a) else 'EOF'
                bv = f'{b[offset]:02x}' if offset < len(b) else 'EOF'
                detail += f'; first mismatch byte {offset}: actual={av}, expected={bv}'
        checks.append({'field': field, 'pass': ok, 'detail': detail})
    return checks


def load_nist(args):
    cases, skipped, sources = [], [], {}
    operations = NIST_NAMES if args.operation == 'all' else [args.operation]
    for op in operations:
        folder = REPO / 'NIST' / NIST_NAMES[op]
        for name in ['prompt.json', 'expectedResults.json', 'provenance.json']:
            p = folder / name
            sources[str(p.relative_to(REPO))] = digest(p)
        # Record current file hashes, but allow locally edited vector files.
        prompt = read_json(folder / 'prompt.json')
        expected = read_json(folder / 'expectedResults.json')
        expected = {(g['tgId'], t['tcId']): t for g in expected['testGroups'] for t in g['tests']}
        level_counts = {}
        for group in prompt['testGroups']:
            level = next(k for k, v in LEVELS.items() if v == group['parameterSet'])
            if args.level != 'all' and level != int(args.level):
                continue
            for test in group['tests']:
                if args.tc_id is not None and test['tcId'] != args.tc_id:
                    continue
                identity = f'{op}_L{level}_tg{group["tgId"]}_tc{test["tcId"]}'
                reason = None
                if op != 'keygen':
                    if group['signatureInterface'] == 'external' and group['preHash'] != 'pure':
                        reason = 'HashML-DSA prehash mode is not implemented by this adapter'
                    elif group['signatureInterface'] == 'internal' and group.get('externalMu'):
                        reason = 'External-mu API is not exposed by the unchanged C reference'
                if reason:
                    skipped.append({'id': identity, 'reason': reason,
                                    'suite': NIST_NAMES[op], 'operation': op, 'level': level,
                                    'tgId': group['tgId'], 'tcId': test['tcId'],
                                    'mode': 'prehash' if group['signatureInterface'] == 'external' else 'external-mu'})
                    continue
                if args.limit is not None and level_counts.get(level, 0) >= args.limit:
                    continue
                level_counts[level] = level_counts.get(level, 0) + 1
                answer = expected[(group['tgId'], test['tcId'])]
                c = dict(test, id=identity, level=level, operation=op,
                         interface=group.get('signatureInterface', 'external'),
                         origin={'suite': NIST_NAMES[op], 'tgId': group['tgId'], 'tcId': test['tcId']})
                if op == 'keygen':
                    c['expected'] = {k: answer[k] for k in ('pk', 'sk')}
                elif op == 'sign':
                    c['rnd'] = '00' * 32 if group['deterministic'] else test['rnd']
                    c['expected'] = {'signature': answer['signature']}
                else:
                    c['expected'] = {'valid': answer['testPassed']}
                cases.append(normalize(c))
    if not cases:
        raise ValueError('No supported cases selected. ' + '; '.join(x['reason'] for x in skipped[:1]))
    return cases, skipped, sources


def keygen_seed_patterns():
    """KG-C02 inputs in the byte order supplied to the C model."""
    return {
        'zeros': bytes(32),
        'ones': b'\xff' * 32,
        'aa55': b'\xaa\x55' * 16,
        '55aa': b'\x55\xaa' * 16,
        'ascending': bytes(range(32)),
        'descending': bytes(reversed(range(32))),
        'uneven': bytes.fromhex('001780c94624f583b9720954edf16b2a3fd08e127ca155d6be63480fb87ad594'),
    }


def uvm_source_token(suite, inputs, expected):
    sim = REPO / 'sim/dilithium'
    sources = [
        Path(__file__), HERE / 'bridge.c', REF / 'sign.c', *(REF / name for name in SOURCES),
        *(sim / name for name in ('run_uvm.do', 'report_uvm_coverage.tcl', 'setup_cyclonev.tcl')),
        *(REPO / 'FPGA/Quartus/dilithium' / name for name in ('dilithium_full.qsf', 'dilithium.sdc')),
        *sorted(REF.glob('*.h')),
        *sorted((REPO / 'src').rglob('*.sv')),
        *sorted((REPO / 'tb_uvm/tb_uvm_dilithium').glob('*.sv')),
    ]
    result = hashlib.sha256()
    for path in sources:
        result.update(f'{path.relative_to(REPO).as_posix()} {digest(path)}\n'.encode('ascii'))
    for part in (suite, inputs, expected):
        result.update(part.encode('ascii'))
    return result.hexdigest()


def uvm_keygen_reference(case, suite, builds):
    """Read the C trace before packing for the coefficient-focused suites."""
    fields = {'key-bit-boundaries': ('t1', 't0'), 'pre-ntt': ('s1_hat',),
              'matrix-coefficients': ('A_hat',)}.get(suite)
    if fields is None:
        return call_c(case, 'keygen', None, builds), ()
    with TemporaryDirectory() as temp:
        trace = Path(temp) / 'keygen.txt'
        keys = call_c(case, 'keygen', trace, builds)
        trace_text = trace.read_text()
    level = case['level']
    rows, columns = {2: (4, 4), 3: (6, 5), 5: (8, 7)}[level]
    extra = []
    for field in fields:
        polynomials = re.findall(rf'^{field}\[(\d+)\](?:\[(\d+)\])? =\s*\n((?:[ \t]+coeff\[[^\n]+\n)+)',
                                 trace_text, flags=re.MULTILINE)
        encoded = bytearray()
        for serial, (index, column, body) in enumerate(polynomials):
            ordinal = int(index)*columns + int(column) if field == 'A_hat' else int(index)
            coefficients = [int(v) for line in body.splitlines()
                            for v in line.split(':', 1)[1].split()]
            if ordinal != serial or len(coefficients) != 256:
                raise ValueError(f'Incomplete C trace for {field}[{index}]')
            for value in coefficients:
                if field in ('s1_hat', 'A_hat'):
                    encoded.extend((value % 8380417).to_bytes(3, 'little'))
                else:
                    encoded.extend(value.to_bytes(2, 'little', signed=True))
        count = {'s1_hat': columns, 'A_hat': rows*columns}.get(field, rows)
        if len(polynomials) != count:
            raise ValueError(f'Missing polynomials in C trace for {field}')
        extra.append(encoded.hex())
    return keys, tuple(extra)


def prepare_uvm(suite, out):
    """Generate the selected KeyGen inputs and C reference keys."""
    jobs, expected, builds = [], [], {}

    # KG-P02 / KG-P09 / KG-C08 BEGIN: Use one C-reference key pair per level.
    fixed_seed_tests = {
        'same-seed-levels': ('KG-C05', 'one fixed seed at all three levels'),
        'seed-input': ('KG-A01', 'seed input to SHAKE256'),
        'seed-expansion': ('KG-A02', 'seed expansion output from SHAKE256'),
        'invalid-command': ('KG-C09', 'invalid opcode, invalid level and a valid recovery'),
        'key-switch': ('KG-P02', 'public-to-secret key switch'),
        'completion-stall': ('KG-P09', 'completion held while a new command is offered'),
        'command-latch': ('KG-C08', 'command pins changed after the start handshake'),
        'ntt-terms': ('KG-A12', 'NTT multiply-add order and accumulation'),
        'unused-inputs': ('KG-C10', 'activity on unused Sign and Verify inputs'),
        'public-key-hash': ('KG-P07', 'hash the public-key bytes transferred by the DUT'),
        'job-ids': ('KG-C06', 'six job IDs including internal wraparound'),
        'key-fields': ('KG-P03', 'public and secret key field boundaries'),
        't1-memory': ('KG-M03', 'packed public polynomial memory'),
        'inverse-add': ('KG-A14', 'inverse NTT followed by the secret addition'),
        'early-ready': ('KG-P10', 'key ready asserted before valid and held high'),
        'reset-start': ('KG-C11', 'stale command during reset and fresh command after reset'),
        'repeat-keygen': ('KG-C04', 'same seed and level with different IDs and stalls'),
        'KG-C12': ('KG-C12', 'repeatable random seeds, level order and job IDs'),
        'key-word-stalls': ('KG-P08', 'stall the first middle and last key words'),
        'memory-reuse': ('KG-M07', 'levels 5 2 5 without clearing memory'),
        'matrix-ring': ('KG-M02', 'reuse matrix slots after reading each polynomial'),
        'busy-start': ('KG-C07', 'pulse a command while busy and hold a valid successor'),
        'key-bit-boundaries': ('KG-P01', 'unpack t1 and t0 and compare against C coefficients'),
        'pre-ntt': ('KG-A09', 'check each Pre-NTT coefficient against C'),
        'pk-host-stall': ('KG-P04', 'stall the external public-key receiver'),
        'pk-hash-stall': ('KG-P05', 'stall the public-key hash input'),
        'pk-both-stall': ('KG-P06', 'stall both public-key receivers'),
        'memory-roles': ('KG-M01', 'check KeyGen memory descriptors'),
        'matrix-coefficients': ('KG-A03', 'compare matrix A coefficients with C'),
        'rounding-boundaries': ('KG-A15', 'KeyGen smoke after focused Power2Round sweep'),
    }
    # KG-P02 / KG-P09 / KG-C08 END
    if suite in fixed_seed_tests:
        # KG-C05 BEGIN: Use one fixed seed for separate C runs at levels 2, 3 and 5.
        test_id, description = fixed_seed_tests[suite]
        seeds = {'same_seed': bytes.fromhex(
            '6dc345710afa3492d78b52f3e109b65720cf914b8e367a0cf056a712db834ed9')}
        # KG-C05 END
    else:
        test_id = 'KG-C02'
        description = 'custom seed patterns'
        seeds = keygen_seed_patterns()

    # KG-C09 BEGIN: Exercise the two top-level errors before sending a valid job.
    if suite == 'invalid-command':
        for serial, (op, p, code, label) in enumerate((
            (3, 0, 2, 'invalid_opcode'),
            (0, 3, 1, 'invalid_level'),
        )):
            jobs.append((serial, op, p, serial, 0, 0, 0, 1, 0, '0' * 64,
                         '0' * 64, '-', '-', '-'))
            expected.append((serial, code, 0, 0, 0, '-', '-', '-', f'{test_id}_{label}'))
    # KG-C09 END

    levels = (2,) if suite == 'invalid-command' else LEVELS
    # KG-C06: Spread six job IDs across all three levels in one run.
    level_jobs = [(p, level, None) for p, level in enumerate(levels)]
    if suite == 'job-ids':
        level_values = tuple(LEVELS)
        level_jobs = [(i % len(level_values), level_values[i % len(level_values)], job_id)
                      for i, job_id in enumerate((0, 1, 0x7fff, 0x8000, 0xfffe, 0xffff))]
    # KG-C04 BEGIN: Pair two jobs at each level with the same seed.
    if suite in ('repeat-keygen', 'busy-start'):
        level_jobs = [job for job in level_jobs for _ in range(2)]
    if suite == 'memory-reuse':
        level_jobs = [(2, 5, 0), (0, 2, 1), (2, 5, 2)]
    # KG-C12 BEGIN: Keep the random campaign repeatable, including its stalls.
    if suite == 'KG-C12':
        rng = random.Random(0x4B47433132)
        ids = rng.sample(range(1 << 16), 6)
        stalled_ids = set(ids[3:])
        level_jobs = [(i % 3, tuple(LEVELS)[i % 3], job_id)
                      for i, job_id in enumerate(ids)]
        rng.shuffle(level_jobs)
    # KG-C12 END
    for p, level, job_id in level_jobs:
        for pattern, seed in seeds.items():
            serial = len(jobs)
            if suite in ('memory-reuse', 'busy-start'):
                seed = hashlib.sha256(seed + bytes([serial])).digest()
            profile = 2 if suite == 'repeat-keygen' and serial % 2 else 0
            label = f'{test_id}_{pattern}' if job_id is None else f'{test_id}_id_{job_id:04x}'
            if suite == 'repeat-keygen':
                label = f'{label}_L{level}_profile{profile}'
            # KG-C12 BEGIN: Every job uses a new seed and a C reference key pair.
            if suite == 'KG-C12':
                seed = rng.randbytes(32)
                profile = 2 if job_id in stalled_ids else 0
            # KG-C12 END
            case = normalize(dict(id=label, operation='keygen', level=level, seed=seed.hex()))
            keys, extra = uvm_keygen_reference(case, suite, builds)
            jobs.append((serial, 0, p, serial if job_id is None else job_id, 0, 0, 0, profile, 0, seed[::-1].hex(),
                         '0' * 64, '-', '-', '-'))
            # KG-C04 END
            row = (serial, 0, 0, 0, 0, keys['pk'], keys['sk'], '-', label)
            # KG-A02 BEGIN: Independently compute rho, rhoprime and K in byte order.
            if suite == 'seed-expansion':
                dimensions = bytes(((4, 4), (6, 5), (8, 7))[p])
                row += (hashlib.shake_256(seed + dimensions).hexdigest(128),)
            # KG-A02 END
            expected.append(row + extra)

    def rows(items):
        return ''.join(' '.join(map(str, item)) + '\n' for item in items)

    inputs, outputs = rows(jobs), rows(expected)
    token = uvm_source_token(suite, inputs, outputs)
    out.mkdir(parents=True, exist_ok=True)
    header = f'{token} {len(jobs)}\n'
    (out / 'uvm_inputs.txt').write_text(
        header
        + f'# {test_id} inputs: {description}. First line: source token, case count.\n'
        + '# Op 0 is KeyGen. Level codes 0, 1, 2 select levels 2, 3, 5. Read seed bytes from the right.\n'
        + '# case op level_code job_id context_bytes message_bytes signature_bytes stall_profile '
        'reset_after_cycles seed randomness first_frame second_frame message\n'
        + inputs,
        encoding='ascii',
    )
    (out / 'uvm_expected.txt').write_text(
        header
        + f'# {test_id} expected outputs: C reference keys. First line: source token, case count.\n'
        + '# Match input and expected rows by case. Read the public and secret keys from the left.\n'
        + '# case done_code done_stage done_detail verify_accept public_key secret_key signature case_label'
        + {'seed-expansion': ' seed_expansion',
           'key-bit-boundaries': ' t1_coefficients_le16 t0_coefficients_le16',
           'pre-ntt': ' s1_hat_coefficients_le24',
           'matrix-coefficients': ' matrix_coefficients_le24'}.get(suite, '') + '\n'
        + outputs,
        encoding='ascii',
    )
    print(f'UVM_PREPARE_PASS:{len(jobs)} {suite} scenarios; token {token}')


def skipped_group_summary(skipped):
    groups = {}
    for item in skipped or []:
        key = (item['operation'], item['level'], item['tgId'], item['mode'])
        groups[key] = groups.get(key, 0) + 1
    return [f"  {op.upper()} level={level} tgId={tgid}: {mode}; {count} cases skipped"
            for (op, level, tgid, mode), count in groups.items()]


def run_cases(cases, out, trace, skipped=None, sources=None, overwrite=False):
    out = out.resolve()
    if out.exists() and any(out.iterdir()) and not overwrite:
        raise ValueError(f'{out} already contains files. Choose another --out, or explicitly use --overwrite.')
    # Even --overwrite only replaces this runner's named files, never deletes a directory.
    out.mkdir(parents=True, exist_ok=True)
    if trace:
        (out / 'traces').mkdir(exist_ok=True)
    cache, results = {}, []
    for i, c in enumerate(cases):
        tag = f'{i+1:04d}_{c["operation"]}_L{c["level"]}'
        def step(op, current):
            p = out / 'traces' / f'{tag}_{op}.txt' if trace else None
            return call_c(current, op, p, cache)
        if c['operation'] == 'roundtrip':
            answer = step('keygen', c)
            current = dict(c, **answer)
            answer.update(step('sign', current))
            current.update(answer)
            answer.update(step('verify', current))
            checks = differences(answer, {'valid': True})
        else:
            answer = step(c['operation'], c)
            checks = []
        checks += differences(answer, c.get('expected', {}))
        results.append({'id': c['id'], 'level': c['level'], 'operation': c['operation'],
                        'outputs': answer, 'checks': checks})
    failures = sum(not x['pass'] for r in results for x in r['checks'])
    compared = sum(bool(r['checks']) for r in results)
    data = {'schema': 'dilithium-golden-v1', 'cases': results}
    write_json(out / 'inputs.json', {'cases': cases})
    write_json(out / 'outputs.json', data)
    write_json(out / 'expected.json', {'schema': 'dilithium-golden-v1', 'cases': [
        {'id': c['id'], 'level': c['level'], 'operation': c['operation'], 'outputs': c['expected']}
        for c in cases if c.get('expected')]})
    write_json(out / 'provenance.json', {'reference': 'Local dilithium-sw-model/ref; original C algorithms unchanged',
        'nist_sources': sources or {}, 'builds': [m for _, m in cache.values()],
        'skipped': skipped or [], 'trace': trace,
        'note': 'Comparison uses stored expected bytes/status; expected values are not generated by C.'})
    lines = [f'Cases executed: {len(results)}; cases with checks: {compared}; failed checks: {failures}',
             f'Skipped unsupported NIST cases: {len(skipped or [])}',
             'NIST expected bytes/status establish output agreement; intermediate traces are local C observations.', '']
    for r in results:
        lines.append(r['id'])
        lines.extend(f'  {"PASS" if x["pass"] else "FAIL"} {x["field"]}: {x["detail"]}' for x in r['checks'])
        if not r['checks']:
            lines.append('  GENERATED ONLY: no expected output supplied')
    summary = skipped_group_summary(skipped)
    lines += ['', 'Skipped groups:'] + summary
    lines += ['', 'Skipped cases:'] + [f'{x["id"]}: {x["reason"]}' for x in skipped or []]
    (out / 'comparison.txt').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    (out / 'outputs_sw.txt').write_text(output_text(results), encoding='ascii')
    print(lines[0]); print(lines[1])
    if summary:
        print('Skipped groups:')
        print('\n'.join(summary))
    print('Files:', out)
    return 1 if failures else 0


def output_text(cases):
    lines = []
    for case in cases:
        lines.append(f'[{case["id"]}] level={case["level"]} operation={case["operation"]}')
        lines.extend(f'{k} = {str(v).lower() if isinstance(v, bool) else v}'
                     for k, v in case['outputs'].items())
        lines.append('')
    return '\n'.join(lines)


def read_outputs(path):
    if path.suffix.lower() != '.txt':
        return read_json(path)['cases']
    cases, current = [], None
    for line in path.read_text(encoding='ascii').splitlines():
        if not line.strip():
            continue
        header = re.fullmatch(r'\[(.+)\] level=(2|3|5) operation=(keygen|sign|verify|roundtrip)', line)
        if header:
            current = dict(id=header[1], level=int(header[2]), operation=header[3], outputs={})
            cases.append(current)
        else:
            if current is None or ' = ' not in line:
                raise ValueError('Malformed output line: ' + line[:80])
            field, value = line.split(' = ', 1)
            if field not in ('pk', 'sk', 'signature', 'valid') or field in current['outputs']:
                raise ValueError('Unknown/duplicate output field: ' + field)
            if field == 'valid':
                if value not in ('true', 'false'):
                    raise ValueError('Verify status must be true or false')
                value = value == 'true'
            else:
                value = hex_bytes(value, field).hex()
            current['outputs'][field] = value
    if not cases or any(not c['outputs'] for c in cases):
        raise ValueError('Empty output file or case')
    return cases


def compare(actual_path, expected_path, report):
    actual, expected = read_outputs(actual_path), read_outputs(expected_path)
    def index(rows):
        result = {}
        for c in rows:
            key = (c['id'], c['level'], c['operation'])
            if key in result:
                raise ValueError('Duplicate comparison case: ' + repr(key))
            result[key] = c
        return result
    a, b = index(actual), index(expected)
    failures, lines = 0, []
    if not b:
        raise ValueError('Expected file contains no cases')
    for key, c in b.items():
        if key not in a:
            lines.append(f'FAIL missing case {key}'); failures += 1; continue
        if not c['outputs']:
            raise ValueError('Expected case has no output fields: ' + repr(key))
        for x in differences(a[key]['outputs'], c['outputs']):
            failures += not x['pass']
            lines.append(f'{"PASS" if x["pass"] else "FAIL"} {key} {x["field"]}: {x["detail"]}')
    for key in a.keys() - b.keys():
        lines.append(f'FAIL unexpected case {key}'); failures += 1
    summary = f'Compared {len(b)} cases; failures: {failures}'
    report.write_text(summary + '\n' + '\n'.join(lines) + '\n', encoding='utf-8')
    print(summary); print('Report:', report.resolve())
    return 1 if failures else 0


# SG-C04 BEGIN: Generate independent keys, signing inputs, and expected signatures.
def prepare_custom_sign_uvm(out):
    builds, inputs, expected = {}, [], []
    for p, level in enumerate(LEVELS):
        seed = hashlib.sha256(f'SG-C04 key {level}'.encode()).hexdigest()
        keys = call_c(normalize(dict(level=level, operation='keygen', seed=seed)),
                      'keygen', None, builds)
        context = hashlib.shake_256(f'SG-C04 context {level}'.encode()).digest((0, 1, 255)[p])
        message = hashlib.shake_256(f'SG-C04 message {level}'.encode()).digest((9, 23, 33)[p])
        # Fixed randomness examples keep this focused test short.
        rnd_index = (5, 9, 0)[p]
        rnd = hashlib.sha256(f'SG-C04 rnd {level} {rnd_index}'.encode()).digest()
        case = normalize(dict(level=level, operation='sign', sk=keys['sk'], rnd=rnd.hex(),
                              context=context.hex(), message=message.hex()))
        sig = call_c(case, 'sign', None, builds)['signature']
        inputs.append(f"{p} 1 {p} {p} {len(context)} {len(message)} {len(sig) // 2} 0 0 "
                      f"{'0' * 64} {rnd[::-1].hex()} {keys['sk']} - {(context + message).hex()}\n")
        expected.append(f"{p} 0 0 0 0 - - {sig} custom_sign_L{level} {keys['pk']}\n")

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f"{uvm_source_token('SG-C04', stimuli, answers)} {len(inputs)}\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(header + '# Custom external Sign commands\n' + stimuli,
                                       encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# C signature followed by the matching public key\n' + answers, encoding='ascii')
    print(f'SG-C04 prepared {len(inputs)} custom C-reference Sign jobs')
# SG-C04 END


# SG-C06 BEGIN: Place formatted external messages around SHAKE256 block edges.
def prepare_sign_hash_boundaries_uvm(out):
    builds, keys, inputs, expected = {}, {}, [], []
    levels = tuple(LEVELS)
    rnd_indices = ((4, 9, 3), (7, 0, 1), (1, 6, 7))
    for block in range(1, 4):
        for neighbor, delta in enumerate((-1, 0, 1)):
            total = 136 * block + delta
            p = (block - 1 + neighbor) % len(levels)
            level = levels[p]
            if level not in keys:
                seed = hashlib.sha256(f'SG-C06 key {level}'.encode()).hexdigest()
                keys[level] = call_c(normalize(dict(level=level, operation='keygen', seed=seed)),
                                     'keygen', None, builds)
            sk = bytes.fromhex(keys[level]['sk'])
            ctx_len = (1, 17, 63)[neighbor]
            context = hashlib.shake_256(f'SG-C06 context {total}'.encode()).digest(ctx_len)
            message = hashlib.shake_256(f'SG-C06 message {total}'.encode()).digest(total - 66 - ctx_len)
            rnd_index = rnd_indices[block - 1][neighbor]
            rnd = hashlib.sha256(f'SG-C06 rnd {total} {rnd_index}'.encode()).digest()
            case = normalize(dict(level=level, operation='sign', sk=sk.hex(), rnd=rnd.hex(),
                                  context=context.hex(), message=message.hex()))
            sig = call_c(case, 'sign', None, builds)['signature']
            mu = hashlib.shake_256(sk[64:128] + bytes((0, ctx_len)) + context + message).hexdigest(64)
            serial = len(inputs)
            inputs.append(f"{serial} 1 {p} {serial} {ctx_len} {len(message)} {len(sig) // 2} 0 0 "
                          f"{'0' * 64} {rnd[::-1].hex()} {sk.hex()} - {(context + message).hex()} 0\n")
            expected.append(f"{serial} 0 0 0 0 - - {sig} L{level}_mu_bytes{total} {mu}\n")

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f"{uvm_source_token('SG-C06', stimuli, answers)} {len(inputs)}\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(
        header + '# External Sign inputs around SHAKE256 block boundaries\n' + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# C reference signature and 64-byte message digest\n' + answers, encoding='ascii')
    print(f'SG-C06 prepared {len(inputs)} C-reference signing jobs')
# SG-C06 END


# VF-C02 / VF-C09 / VF-C12 BEGIN: Generate Verify inputs entirely in software.
VERIFY_MESSAGE_SUITES = ('VF-C02', 'VF-C09', 'VF-C12')


def prepare_verify_message_uvm(suite, out):
    builds, inputs, expected = {}, [], []
    lengths = (135, 136, 137, 271, 272, 273, 407, 408, 409)
    if suite == 'VF-C09':
        cases = [((i // 3 + i % 3) % 3, total, (1, 17, 63)[i % 3])
                 for i, total in enumerate(lengths)]
    else:
        cases = [(p, 66 + ctx_len + 19 + p, ctx_len)
                 for p, ctx_len in enumerate((0, 17, 255))]
    keys = {}
    for p, total, ctx_len in cases:
        level = tuple(LEVELS)[p]
        label = f'{suite}_L{level}_mu{total}'
        if p not in keys:
            seed = hashlib.sha256(f'{suite} key {level}'.encode()).hexdigest()
            keys[p] = call_c(normalize(dict(level=level, operation='keygen', seed=seed)),
                             'keygen', None, builds)
        pk, sk = keys[p]['pk'], keys[p]['sk']
        context = hashlib.shake_256(f'{label} context'.encode()).digest(ctx_len)
        message = hashlib.shake_256(f'{label} message'.encode()).digest(total - 66 - ctx_len)
        rnd = hashlib.sha256(f'{label} randomness'.encode()).hexdigest()
        sign = normalize(dict(level=level, operation='sign', sk=sk, rnd=rnd,
                              context=context.hex(), message=message.hex()))
        sig = call_c(sign, 'sign', None, builds)['signature']
        variants = [(0, context, message, True)]
        if suite == 'VF-C02':
            changed = message[:-1] + bytes((message[-1] ^ 0x80,))
            variants.append((0, context, changed, False))
        if suite == 'VF-C12':
            variants.append((1, b'', bytes((0, ctx_len)) + context + message, True))
        for mode, ctx, body, want_valid in variants:
            verify = normalize(dict(level=level, operation='verify', pk=pk, signature=sig,
                                    interface='internal' if mode else 'external',
                                    context=ctx.hex(), message=body.hex()))
            valid = call_c(verify, 'verify', None, builds)['valid']
            if valid != want_valid:
                raise ValueError(f'{label}: unexpected C reference verdict')
            mprime = body if mode else bytes((0, len(ctx))) + ctx + body
            mu = hashlib.shake_256(hashlib.shake_256(bytes.fromhex(pk)).digest(64) + mprime).hexdigest(64)
            serial = len(inputs)
            inputs.append(f"{serial} 2 {p} {serial} {len(ctx)} {len(body)} {len(sig) // 2} 0 0 "
                          f"{'0' * 64} {'0' * 64} {pk} {sig} {(ctx + body).hex()} {mode}\n")
            expected.append(f"{serial} 0 0 0 {int(valid)} - - - {label}_{serial} {mu}\n")

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f"{uvm_source_token(suite, stimuli, answers)} {len(inputs)}\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(header + '# Custom Verify commands\n' + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(header + '# C verdict and 64-byte SHAKE256 digest\n' + answers,
                                         encoding='ascii')
    print(f'{suite} prepared {len(inputs)} C-reference Verify jobs')
# VF-C02 / VF-C09 / VF-C12 END


# SG-I04 / SG-I05 / SG-I06 / SG-I07 BEGIN: Generate malformed Sign frame commands.
def prepare_sign_framing_uvm(suite, out):
    sys.path.insert(0, str(REPO / 'sim/dilithium'))
    from prepare_nist import nist_sign_cases

    corpus = nist_sign_cases(True)
    builds, inputs, expected = {}, [], []
    for p, level in enumerate(LEVELS):
        tc = (191, 41, 71)[p]
        c = next(c for c in corpus if c['p'] == p and c['tc'] == tc)
        ctx, message, key, rnd = c['ctx'], c['msg'], c['sk'], c['rnd']
        case = normalize(dict(level=level, operation='sign', sk=key.hex(), rnd=rnd.hex(),
                              context=ctx.hex(), message=message.hex()))
        signature = call_c(case, 'sign', None, builds)['signature']
        if c['internal'] or bytes.fromhex(signature) != c['signature']:
            raise ValueError(f'{suite}: external C reference differs from NIST case {tc}')
        words = len(key) // 8
        middle, last = words // 2, words - 1
        if suite == 'SG-I04':
            scenarios = (
                ('wrong_first', 0, 0, 65535),
                ('duplicate_middle', 0, middle, middle - 1),
                ('skip_middle', 0, middle, middle + 1),
                ('reorder_middle', 0, middle, middle - 2),
                ('duplicate_last', 0, last, last - 1),
                ('skip_last', 0, last, last + 1),
            )
        elif suite == 'SG-I07':
            scenarios = (
                ('reset_inside_key', 0, middle, 0),
                ('missing_message_reset', 1, 0, words),
                ('reset_inside_message', 1, 1, 0),
            )
        else:
            scenarios = ()
        fixture_cases = [
            (name, frame, word, wire_index, -1, -1, 0, ctx, message, rnd, '-')
            for name, frame, word, wire_index in scenarios
        ]
        if suite == 'SG-I05':
            # All legal key words are eight bytes. Offer a late last as an extra word.
            fixture_cases.extend(
                (f'key_bytes_{count}', 0, middle, -1, count, -1, 0, b'', b'', rnd, '-')
                for count in range(16) if count != 8
            )
            fixture_cases.extend(
                (name, 0, word, -1, -1, last_flag, extra, b'', b'', rnd, '-')
                for name, word, last_flag, extra in (
                    ('early_last', middle, 1, 0), ('missing_last', last, 0, 0),
                    ('late_last', last, 0, 1),
                )
            )
            empty_case = dict(case, context='', message='')
            empty_sig = call_c(empty_case, 'sign', None, builds)['signature']
            fixture_cases.append(('surplus_after_key', -1, 0, -1, -1, -1, 1,
                                  b'', b'', rnd, empty_sig))
        else:
            if suite == 'SG-I06':
                for tail in range(1, 9):
                    body = bytes(range(16 + tail))
                    fixture_cases.extend(
                        (f'tail{tail}_{name}', 1, 2, index, count, last_flag, 0, b'', body, rnd, '-')
                        for name, index, count, last_flag in (
                            ('count', -1, tail - 1, -1), ('index', 3, -1, -1),
                            ('last', -1, -1, 0),
                        )
                    )
            fixture_cases.append(('recovery', -1, 0, -1, -1, -1, 0, ctx, message, rnd, signature))
        for variant, (name, frame, word, wire_index, count, last_flag, extra,
                      case_context, case_message, case_rnd, expected_sig) in enumerate(fixture_cases):
            serial = len(inputs)
            status = '3 1 3' if frame == 0 else '4 2 2' if frame == 1 else '0 0 0'
            body = (case_context + case_message).hex() or '-'
            inputs.append(f"{serial} 1 {p} {serial} {len(case_context)} {len(case_message)} "
                          f"{len(signature) // 2} 0 0 {'0' * 64} {case_rnd[::-1].hex()} {key.hex()} - {body} "
                          f"{variant} {frame} {word} {wire_index} {count} {last_flag} {extra}\n")
            expected.append(f"{serial} {status} 0 - - {expected_sig} L{level}_{name}\n")

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f'{uvm_source_token(suite, stimuli, answers)} {len(inputs)}\n'
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(
        header + '# Extra fields are variant, fault frame, word, index, byte count, last, and extra key word\n'
        '# Frame: 0 key, 1 body, -1 no fault. Index, count and last: -1 keeps the legal value.\n'
        + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# Expected status and complete signature for each recovery job\n' + answers,
        encoding='ascii')
    print(f'{suite} prepared {len(inputs)} Sign jobs including three C-checked recoveries')
# SG-I04 / SG-I05 / SG-I06 / SG-I07 END


# SG-Z03 BEGIN: Follow a truncated Sign command with a different job using its ID.
def prepare_sign_reset_recovery_uvm(out):
    sys.path.insert(0, str(REPO / 'sim/dilithium'))
    from prepare_nist import nist_sign_cases

    corpus = nist_sign_cases(True)
    levels = tuple(LEVELS)
    abort_cases = [next(c for c in corpus if c['p'] == p and c['tc'] == tc)
                   for p, tc in enumerate((2, 37, 72))]
    recovery_cases = [next(c for c in corpus if c['p'] == p and c['tc'] == tc)
                      for p, tc in enumerate((191, 41, 71))]
    builds, inputs, expected = {}, [], []

    def sign_row(serial, p, job_id, profile, wait, c):
        return (f"{serial} 1 {p} {job_id} {len(c['ctx'])} {len(c['msg'])} {len(c['signature'])} "
                f"{profile} {wait} {'0' * 64} {c['rnd'][::-1].hex()} {c['sk'].hex()} - "
                f"{(c['ctx'] + c['msg']).hex()}\n")

    for p, level in enumerate(levels):
        for variant in range(3):
            serial = len(inputs)
            job_id = serial
            abort_case = abort_cases[p]
            if abort_case['internal'] or len(abort_case['ctx']) + len(abort_case['msg']) <= 8:
                raise ValueError('SG-Z03 requires a multiword external Sign frame')
            inputs.append(sign_row(serial, p, job_id, int(variant != 2), 128, abort_case))
            expected.append(f"{serial} 0 0 0 0 - - - L{level}_abort_{variant}\n")
            serial += 1
            if variant == 2:
                seed = hashlib.sha256(f'SG-Z03 KeyGen level {level}'.encode()).digest()
                keys = call_c(normalize(dict(level=level, operation='keygen', seed=seed.hex())),
                              'keygen', None, builds)
                inputs.append(f"{serial} 0 {p} {job_id} 0 0 0 {variant} 0 "
                              f"{seed[::-1].hex()} {'0' * 64} - - -\n")
                expected.append(f"{serial} 0 0 0 0 {keys['pk']} {keys['sk']} - L{level}_to_keygen\n")
                continue
            recovery_p = (p + variant) % len(levels)
            c = recovery_cases[recovery_p]
            case = normalize(dict(level=levels[recovery_p], operation='sign', sk=c['sk'].hex(),
                                  rnd=c['rnd'].hex(), context=c['ctx'].hex(), message=c['msg'].hex()))
            signature = call_c(case, 'sign', None, builds)['signature']
            if c['internal'] or bytes.fromhex(signature) != c['signature']:
                raise ValueError('SG-Z03 recovery signature differs from the external NIST reference')
            inputs.append(sign_row(serial, recovery_p, job_id, variant, 0, c))
            origin = ('new_inputs', 'new_level')[variant]
            expected.append(f"{serial} 0 0 0 0 - - {signature} L{level}_{origin}\n")

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f"{uvm_source_token('SG-Z03', stimuli, answers)} {len(inputs)}\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(
        header + '# Truncated Sign followed by a same-ID Sign or KeyGen command\n' + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# Expected keys and signatures for completed recovery jobs\n' + answers, encoding='ascii')
    print('SG-Z03 prepared nine abort and recovery pairs')
# SG-Z03 END


# KG-R03 / KG-R04: Pair each canceled KeyGen with a C-checked recovery.
def prepare_keygen_reset_uvm(suite, out):
    sys.path.insert(0, str(REPO / 'sim/dilithium'))
    from prepare_nist import nist_verify_corpus

    levels = tuple(LEVELS)
    verify_cases = nist_verify_corpus(False)[0] if suite == 'KG-R04' else []
    builds, inputs, expected = {}, [], []

    def add_keygen(p, identifier, profile, abort, seed, label):
        serial = len(inputs)
        keys = {} if abort else call_c(
            normalize(dict(level=levels[p], operation='keygen', seed=seed.hex())),
            'keygen', None, builds)
        inputs.append(f"{serial} 0 {p} {identifier} 0 0 0 {profile} {abort} "
                      f"{seed[::-1].hex()} {'0' * 64} - - -\n")
        expected.append(f"{serial} 0 0 0 0 {keys.get('pk', '-')} {keys.get('sk', '-')} - {label}\n")

    for p, level in enumerate(levels):
        for variant in range(3):
            identifier = len(inputs)
            label = f'{suite}_L{level}_{variant}'
            seed = hashlib.sha256(label.encode()).digest()
            target = variant if suite == 'KG-R03' else 0
            add_keygen(p, identifier, target, 40000, seed, f'{label}_abort')
            if suite == 'KG-R04' and variant == 2:
                c = next(c for c in verify_cases if c['p'] == p and c['valid'] and not c['internal'])
                ctx, msg, sig, pk = c['ctx'], c['msg'], c['sig'], c['pk']
                answer = call_c(normalize(dict(level=level, operation='verify', pk=pk.hex(),
                                               signature=sig.hex(), context=ctx.hex(),
                                               message=msg.hex())), 'verify', None, builds)
                if not answer['valid']:
                    raise ValueError(f'{label}: C model rejected the Verify recovery')
                serial = len(inputs)
                inputs.append(f"{serial} 2 {p} {identifier} {len(ctx)} {len(msg)} {len(sig)} 2 0 "
                              f"{'0' * 64} {'0' * 64} {pk.hex()} {sig.hex()} "
                              f"{(ctx + msg).hex() or '-'}\n")
                expected.append(f"{serial} 0 0 0 1 - - - {label}_verify\n")
            else:
                new_level = (p + 1) % len(levels) if suite == 'KG-R04' and variant == 1 else p
                new_seed = hashlib.sha256(seed).digest() if suite == 'KG-R04' and variant == 0 else seed
                add_keygen(new_level, identifier, variant, 0, new_seed, f'{label}_recovery')

    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f"{uvm_source_token(suite, stimuli, answers)} {len(inputs)}\n"
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(header + '# KeyGen abort and recovery pairs\n' + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(header + '# C reference keys or Verify verdict\n' + answers,
                                         encoding='ascii')
    print(f'{suite} prepared {len(inputs) // 2} abort and recovery pairs')


def prepare_sign_rejection_uvm(suite, out):
    """Expand NIST's seed and validate the C reference against both published hashes."""
    kats = REPO / 'NIST/ML-DSA-sigGen-FIPS204/rejection_kats.txt'
    builds, inputs, expected = {}, [], []
    for line in kats.read_text(encoding='ascii').splitlines():
        if not line or line.startswith('#'):
            continue
        test, label, level_text, seed, key_hash, message, sig_hash, reasons = line.split()
        if test != suite:
            continue
        level = int(level_text)
        if not re.fullmatch('[1-4]+', reasons) or (suite == 'SG-R03' and len(reasons) < 32):
            raise ValueError(f'{label}: invalid rejection expectations')
        keys = call_c(normalize(dict(level=level, operation='keygen', seed=seed)),
                      'keygen', None, builds)
        if hashlib.sha256(bytes.fromhex(keys['pk'] + keys['sk'])).hexdigest() != key_hash:
            raise ValueError(f'{label}: C key pair differs from the NIST hash')
        case = normalize(dict(level=level, operation='sign', interface='internal',
                              message=message, sk=keys['sk'], rnd='00' * 32))
        sig = call_c(case, 'sign', None, builds)['signature']
        if hashlib.sha256(bytes.fromhex(sig)).hexdigest() != sig_hash:
            raise ValueError(f'{label}: C signature differs from the NIST hash')
        i = len(inputs)
        inputs.append(f"{i} 1 {tuple(LEVELS).index(level)} {i} 0 {len(message)//2} "
                      f"{len(sig)//2} 0 0 {'0'*64} {'0'*64} {keys['sk']} - {message} 1\n")
        expected.append(f'{i} 0 0 0 0 - - {sig} {label} {reasons}\n')
    if not inputs:
        raise ValueError(f'{suite}: no rejection KATs')
    stimuli, answers = ''.join(inputs), ''.join(expected)
    token = uvm_source_token(suite, stimuli, answers)
    header = f'{token} {len(inputs)}\n'
    out.mkdir(parents=True, exist_ok=True)
    (out / 'uvm_inputs.txt').write_text(
        header + '# case op level_code job_id ctx_bytes msg_bytes sig_bytes stall_profile '
        'reset_cycles seed rnd secret_key unused formatted_message internal_message\n' + stimuli,
        encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# case done_code done_stage done_detail verify_accept public_key secret_key '
        'signature case_label rejection_reason_order\n' + answers, encoding='ascii')
    print(f'{suite} NIST KEY/SIGNATURE HASH PASS   {len(inputs)} fixtures checked')


# SG-R01 / SG-A05 / SG-A06 / SG-A09 / VF-A02 BEGIN
ARITHMETIC_SUITES = ('SG-R01', 'SG-A05', 'SG-A06', 'SG-A09', 'VF-A02', 'SG-C03', 'SG-P06', 'SG-C15',
                     'SG-C12', 'SG-C10', 'SG-C11', 'SG-C14', 'SG-I08', 'SG-I09', 'SG-P01', 'SG-P04', 'SG-P07')


# SG-C12 BEGIN: Build invalid headers with one error at a time.
def add_invalid_sign_commands(inputs, expected):
    def reject(level_code, context, message_len, internal, label):
        serial = len(inputs)
        inputs.append(f"{serial} 1 {level_code} {serial} {context} {message_len} 0 0 0 "
                      f"{'0' * 64} {'0' * 64} - - - {internal}\n")
        expected.append(f"{serial} 1 0 0 0 - - - SG-C12_{label}_{serial} -\n")

    reject(3, 0, 0, 0, 'invalid_level')
    for p in range(3):
        for context in range(256, 512):
            reject(p, context, 0, 0, 'oversized_context')
        for context in range(1, 256):
            reject(p, context, 0, 1, 'internal_with_context')
        for context in range(256):
            reject(p, context, 65536 - 66 - context, 0, 'external_length_overflow')
        for message_len in (65536 - 64, 65535):
            reject(p, 0, message_len, 1, 'internal_length_overflow')
# SG-C12 END


# SG-C11 BEGIN: Reference the bytes implied by each deliberate change.
def add_sign_message_variants(c, case, label, builds, inputs, expected):
    ctx, msg = c['ctx'], c['msg']
    if c['internal'] or not ctx:
        raise ValueError(f'{label}: expected an external NIST case with context')
    mprime = bytes((0, len(ctx))) + ctx + msg
    changed_prefix = b'\x01' + mprime[1:]
    for mode, body, mutation in ((0, mprime, 'wrong_mode'), (1, changed_prefix, 'changed_prefix')):
        altered = dict(case, interface='internal' if mode else 'external',
                       context='', message=body.hex())
        sig = call_c(normalize(altered), 'sign', None, builds)['signature']
        # External mode prepends a domain byte and an empty-context length.
        formatted = body if mode else b'\x00\x00' + body
        mu = hashlib.shake_256(c['sk'][64:128] + formatted).hexdigest(64)
        serial = len(inputs)
        inputs.append(f"{serial} 1 {c['p']} {serial} 0 {len(body)} {len(sig) // 2} 0 0 "
                      f"{'0' * 64} {c['rnd'][::-1].hex()} {c['sk'].hex()} - {body.hex()} {mode}\n")
        expected.append(f"{serial} 0 0 0 0 - - {sig} {label}_{mutation} {mu}\n")
# SG-C11 END


def prepare_arithmetic_uvm(suite, out):
    """Select short NIST inputs and compute the requested internal answers."""
    sys.path.insert(0, str(REPO / 'sim/dilithium'))
    import prepare_nist as math

    def words(values):
        return b''.join(v.to_bytes(3, 'little') for v in values).hex()

    builds, inputs, expected = {}, [], []
    # SG-C12: Follow the invalid commands with one C-checked Sign job per level.
    if suite == 'SG-C12':
        add_invalid_sign_commands(inputs, expected)
    verify = suite == 'VF-A02'
    corpus = math.nist_verify_corpus(True)[0] if verify else math.nist_sign_cases(True)
    for p, level in enumerate(LEVELS):
        reasons = '-'
        if verify:
            c = next(c for c in corpus if c['p'] == p and c['valid'])
        else:
            tc = {
                'SG-C03': (109, 224, 359),
                'SG-C10': (191, 41, 72),
                'SG-C14': (191, 41, 71),
                'SG-C11': (191, 41, 72),
                # SG-I08: Each case signs on the first attempt and has a partial input word.
                'SG-I08': (191, 41, 71),
                'SG-I09': (191, 41, 71),
                'SG-P01': (191, 41, 71),
                'SG-P04': (191, 41, 71),
                'SG-P07': (191, 41, 71),
            }.get(suite, (116, 219, 66))[p]
            c = next(c for c in corpus if c['p'] == p and c['tc'] == tc)
        label = f"{'verify' if verify else 'sign'}_L{level}_tg{c['tg']}_tc{c['tc']}"
        ctx, msg = c['ctx'], c['msg']
        case = dict(level=level, operation='verify' if verify else 'sign',
                    interface='internal' if c['internal'] else 'external',
                    context=ctx.hex(), message=msg.hex())
        if verify:
            case.update(pk=c['pk'].hex(), signature=c['sig'].hex())
        else:
            case.update(sk=c['sk'].hex(), rnd=c['rnd'].hex())
        answer = call_c(normalize(case), case['operation'], None, builds)
        if suite == 'SG-C11':
            if bytes.fromhex(answer['signature']) != c['signature']:
                raise ValueError(f'{label}: baseline C signature differs from NIST')
            add_sign_message_variants(c, case, label, builds, inputs, expected)
            continue
        streams = []
        if verify:
            if not answer['valid']:
                raise ValueError(f'{label}: C model rejected the published valid signature')
            digest = c['sig'][:(32, 48, 64)[p]]
        else:
            if bytes.fromhex(answer['signature']) != c['signature']:
                raise ValueError(f'{label}: C signature differs from the published signature')
            model = math.sign_model(c['i'], True)
            # SG-C03 BEGIN: Use one unambiguous rejection at each level.
            if suite in ('SG-C03', 'SG-C10'):
                rejected = model['chain'][:-1]
                if any(len(attempt['violations']) != 1 for attempt in rejected):
                    raise ValueError(f'{label}: ambiguous rejection order')
                if suite == 'SG-C03' and len(rejected) != 1:
                    raise ValueError(f'{label}: expected exactly one rejection')
                reasons = ''.join(str(attempt['violations'][0]) for attempt in rejected) or '-'
            elif model['attempts'] != 1:
                raise ValueError(f'{label}: selected case needs more than one attempt')
            # SG-C03 END
            digest = model['chain'][0]['digest']
        k, l = ((4, 4), (6, 5), (8, 7))[p]
        if suite in ('SG-A09', 'VF-A02'):
            xof = hashlib.shake_256(digest).digest(4096)
            challenge, used = math.reference.sample(3, p, xof)
            byte_words = [v for byte in xof[:used] for v in (byte, 0, 0, 0)]
            streams = [words(challenge), words(math.ntt_reference.forward(challenge)),
                       words(byte_words)]
        elif suite in ('SG-A05', 'SG-A06'):
            matrix = [math.reference.sample(0, p, hashlib.shake_128(
                c['sk'][:32] + bytes((col, row))).digest(4096))[0]
                for row in range(k) for col in range(l)]
            if suite == 'SG-A05':
                streams = [words(v for poly in matrix for v in poly)]
            else:
                seed = model['seed']
                yhat = [math.ntt_reference.forward(math.reference.sample(2, p,
                        hashlib.shake_256(seed + col.to_bytes(2, 'little')).digest(4096))[0])
                        for col in range(l)]
                mac, inverse, low, high = [], [], [], []
                for row in range(k):
                    acc = [0] * 256
                    for col in range(l):
                        acc = [(s + a*y) % 8380417 for s, a, y in zip(
                            acc, matrix[row*l + col], yhat[col], strict=True)]
                        mac.extend(acc)
                    result = math.ntt_reference.inverse(acc)
                    inverse.extend(result)
                    for value in result:
                        upper, lower = math.mathematical_decompose(value, p)
                        high.append(upper)
                        low.append(lower % 8380417)
                streams = [words(mac), words(inverse), words(low), words(high)]
        sig = c['sig'] if verify else c['signature']
        first = c['pk'] if verify else c['sk']
        rnd = bytes(32) if verify else c['rnd']
        body = (ctx + msg).hex() or '-'
        # SG-C15: Set the two unused fields even on the accepting clock.
        command_seed = 'f' * 64 if suite == 'SG-C15' else '0' * 64
        command_siglen = 65535 if suite == 'SG-C15' else len(sig)
        # SG-C10 BEGIN: Use the same formatted message through both interfaces.
        if suite in ('SG-C10', 'SG-C14'):
            if c['internal'] or not ctx:
                raise ValueError(f'{label}: expected an external NIST case with context')
            mprime = bytes((0, len(ctx))) + ctx + msg
            internal_case = dict(case, interface='internal', context='', message=mprime.hex())
            internal_answer = call_c(normalize(internal_case), 'sign', None, builds)
            if internal_answer['signature'] != answer['signature']:
                raise ValueError(f'{label}: reference interfaces produced different signatures')
            for mode, context_data, message_data in ((0, ctx, msg), (1, b'', mprime)):
                serial = len(inputs)
                inputs.append(f"{serial} 1 {p} {serial} {len(context_data)} {len(message_data)} "
                              f"{len(sig)} 0 0 {'0' * 64} {rnd[::-1].hex()} {first.hex()} - "
                              f"{(context_data + message_data).hex()} {mode}\n")
                expected.append(f"{serial} 0 0 0 0 - - {sig.hex()} {label}_mode{mode} "
                                f"{reasons} {model['mu'].hex()}\n")
            continue
        # SG-C10 END
        # SG-I09 BEGIN: Truncate each frame, then retry the full job with the same ID.
        if suite == 'SG-I09':
            if c['internal'] or len(ctx) + len(msg) <= 8:
                raise ValueError(f'{label}: expected an external message of more than one word')
            for truncated_frame, frame_name in enumerate(('key', 'message')):
                job_id = len(inputs)
                for wait in (128, 0):
                    serial = len(inputs)
                    origin = f'{label}_{frame_name}_{"reset" if wait else "recovery"}'
                    inputs.append(f"{serial} 1 {p} {job_id} {len(ctx)} {len(msg)} {len(sig)} "
                                  f"{truncated_frame} {wait} {'0' * 64} {rnd[::-1].hex()} "
                                  f"{first.hex()} - {body} 0\n")
                    expected.append(f"{serial} 0 0 0 0 - - {sig.hex() if wait == 0 else '-'} {origin} -\n")
            continue
        # SG-I09 END
        # SG-C03 BEGIN: Only the ID and transport profile change in each pair.
        # SG-P07: Keep the inputs identical while changing output readiness.
        profiles = {'SG-C03': (0, 2), 'SG-P07': (0, 1, 2, 3)}.get(suite, (0,))
        for profile in profiles:
            serial = len(inputs)
            job_id = 65535 - p if suite == 'SG-C03' and profile else serial
            origin = f'{label}_profile{profile}' if len(profiles) > 1 else label
            inputs.append(f"{serial} {2 if verify else 1} {p} {job_id} {len(ctx)} {len(msg)} "
                          f"{command_siglen} {profile} 0 {command_seed} {rnd[::-1].hex()} {first.hex()} "
                          f"{sig.hex() if verify else '-'} {body} {int(c['internal'])}\n")
            expected.append(f"{serial} 0 0 0 {int(verify)} - - {'-' if verify else sig.hex()} {origin}"
                            + ('' if verify else f' {reasons}')
                            + (' ' + ' '.join(streams) if streams else '') + '\n')
        # SG-C03 END
    stimuli, answers = ''.join(inputs), ''.join(expected)
    header = f'{uvm_source_token(suite, stimuli, answers)} {len(inputs)}\n'
    out.mkdir(parents=True, exist_ok=True)
    input_comment = ('# Invalid Sign commands followed by NIST recovery commands\n'
                     if suite == 'SG-C12' else
                     '# NIST-derived commands with a changed mode or message prefix\n'
                     if suite == 'SG-C11' else '# Prepared NIST commands\n')
    expected_comment = ('# Expected error status or C-checked NIST recovery signature\n'
                        if suite == 'SG-C12' else
                        '# Expected signature, rejection order, and 64-byte message digest\n'
                        if suite in ('SG-C10', 'SG-C14') else
                        '# C signature and 64-byte digest for the altered input\n'
                        if suite == 'SG-C11' else
                        '# NIST result followed by test-specific arithmetic streams (24-bit little-endian lanes)\n')
    (out / 'uvm_inputs.txt').write_text(header + input_comment + stimuli, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + expected_comment + answers, encoding='ascii')
    if suite == 'SG-C12':
        print(f'{suite} prepared {len(inputs) - len(LEVELS)} invalid commands and '
              f'{len(LEVELS)} C-checked NIST recovery cases')
    elif suite == 'SG-C11':
        print(f'{suite} prepared {len(inputs)} C-reference Sign variants from NIST inputs')
    else:
        print(f'{suite} prepared {len(inputs)} C-checked NIST cases')
# SG-R01 / SG-A05 / SG-A06 / SG-A09 / VF-A02 END


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest='command', required=True)
    uvm = sub.add_parser('uvm', help='Generate inputs and C expectations for the UVM testbench')
    uvm.add_argument('--suite', choices=('seed-patterns', 'same-seed-levels', 'seed-input',
                                        'seed-expansion', 'invalid-command', 'key-switch',
                                        'completion-stall', 'command-latch', 'ntt-terms',
                                        'unused-inputs', 'public-key-hash', 'job-ids',
                                        'key-fields', 't1-memory', 'inverse-add', 'early-ready',
                                        'reset-start', 'repeat-keygen', 'key-word-stalls',
                                        'memory-reuse', 'matrix-ring', 'busy-start',
                                        'key-bit-boundaries', 'pre-ntt', 'pk-host-stall', 'pk-hash-stall',
                                        'pk-both-stall', 'memory-roles', 'matrix-coefficients',
                                        'rounding-boundaries', 'KG-C12', 'SG-C04', 'SG-C06', 'SG-I04',
                                        'SG-I05', 'SG-I06', 'SG-I07',
                                        'SG-R02', 'SG-R03', 'SG-Z03', 'KG-R03', 'KG-R04'
                                        ) + ARITHMETIC_SUITES + VERIFY_MESSAGE_SUITES,
                     default='seed-patterns')
    uvm.add_argument('--out', type=Path, required=True, help='Directory for UVM fixture files')
    n = sub.add_parser('nist', help='Run stored official NIST inputs against stored expected results')
    n.add_argument('--operation', choices=['all', *NIST_NAMES], default='all')
    n.add_argument('--level', choices=['all', '2', '3', '5'], default='all')
    n.add_argument('--tc-id', type=int, help='Case ID within the chosen suite')
    n.add_argument('--limit', type=int, help='Maximum supported cases per operation and level')
    c = sub.add_parser('custom', help='Run your own JSON inputs')
    c.add_argument('--input', type=Path, required=True)
    for parser in (n, c):
        parser.add_argument('--out', type=Path, default=HERE / 'output')
        parser.add_argument('--trace', action='store_true', help='Write actual matrices and intermediates (can be large)')
        parser.add_argument('--overwrite', action='store_true', help='Replace named outputs in an existing output folder')
    cmp = sub.add_parser('compare', help='Compare outputs.json with expected.json or another outputs.json')
    cmp.add_argument('--actual', type=Path, required=True)
    cmp.add_argument('--expected', type=Path, required=True)
    cmp.add_argument('--report', type=Path, default=HERE / 'comparison.txt')
    args = p.parse_args()
    if args.command == 'uvm':
        if args.suite in ('KG-R03', 'KG-R04'):
            return prepare_keygen_reset_uvm(args.suite, args.out)
        if args.suite in VERIFY_MESSAGE_SUITES:
            return prepare_verify_message_uvm(args.suite, args.out)
        if args.suite == 'SG-C06':
            return prepare_sign_hash_boundaries_uvm(args.out)
        if args.suite == 'SG-Z03':
            return prepare_sign_reset_recovery_uvm(args.out)
        if args.suite in ('SG-I04', 'SG-I05', 'SG-I06', 'SG-I07'):
            return prepare_sign_framing_uvm(args.suite, args.out)
        if args.suite == 'SG-C04':
            return prepare_custom_sign_uvm(args.out)
        if args.suite in ARITHMETIC_SUITES:
            return prepare_arithmetic_uvm(args.suite, args.out)
        if args.suite in ('SG-R02', 'SG-R03'):
            return prepare_sign_rejection_uvm(args.suite, args.out)
        return prepare_uvm(args.suite, args.out)
    if args.command == 'compare':
        return compare(args.actual, args.expected, args.report)
    if args.command == 'nist':
        if args.limit is not None and args.limit < 1:
            raise ValueError('--limit must be positive')
        cases, skipped, sources = load_nist(args)
    else:
        data = read_json(args.input)
        cases = [normalize(c) for c in data['cases']]
        if not cases:
            raise ValueError('Input contains no cases')
        skipped, sources = [], {str(args.input.resolve()): digest(args.input)}
    ids = [(c['id'], c['level'], c['operation']) for c in cases]
    if len(set(ids)) != len(ids):
        raise ValueError('Duplicate input case identities')
    return run_cases(cases, args.out, args.trace, skipped, sources, args.overwrite)


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, KeyError, OSError, subprocess.SubprocessError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        sys.exit(2)
