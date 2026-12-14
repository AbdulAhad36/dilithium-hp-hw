"""Compare software/hardware text outputs without running either model."""

import argparse
import csv
import hashlib
import json
import re
from pathlib import Path


HEADER = re.compile(r"\[(.+)\] level=(2|3|5) operation=(keygen|sign|verify)")
FIELDS = {"keygen": {"pk", "sk"}, "sign": {"signature"}, "verify": {"valid"}}


def read_cases(path, operation):
    cases = {}
    current = None
    for number, raw in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
        line = raw.strip()
        if not line:
            continue
        match = HEADER.fullmatch(line)
        if match:
            key = (match[1], int(match[2]), match[3])
            if key in cases:
                raise ValueError(f"{path}:{number}: duplicate case {key[0]}")
            current = {}
            cases[key] = current
            continue
        if current is None or " = " not in line:
            raise ValueError(f"{path}:{number}: invalid output line")
        field, value = line.split(" = ", 1)
        if field not in FIELDS[key[2]] or field in current:
            raise ValueError(f"{path}:{number}: unexpected/duplicate field {field}")
        if field == "valid":
            if value not in ("true", "false"):
                raise ValueError(f"{path}:{number}: valid must be true or false")
            current[field] = value == "true"
        else:
            if not re.fullmatch(r"(?:[0-9a-fA-F]{2})+", value):
                raise ValueError(f"{path}:{number}: {field} must contain hex byte pairs")
            current[field] = bytes.fromhex(value)
    if not cases:
        raise ValueError(f"{path}: no cases found")
    for key, fields in cases.items():
        if fields.keys() != FIELDS[key[2]]:
            raise ValueError(f"{path}: {key[0]} requires {sorted(FIELDS[key[2]])}")
    return {key: fields for key, fields in cases.items()
            if operation == "all" or key[2] == operation}


def compare(sw, hw):
    lines = []
    failed_cases = failed_fields = 0
    counts = {op: 0 for op in FIELDS}
    for key in dict.fromkeys([*sw, *hw]):
        label, level, operation = key
        counts[operation] += 1
        prefix = f"[{label}] level={level} operation={operation}"
        if key not in sw or key not in hw:
            lines.append(f"FAIL {prefix}: missing from {'software' if key not in sw else 'hardware'} file")
            failed_cases += 1
            continue
        failures = []
        for field in sorted(FIELDS[operation]):
            expected, actual = sw[key][field], hw[key][field]
            if expected == actual:
                continue
            failed_fields += 1
            if field == "valid":
                failures.append(f"valid: SW={str(expected).lower()} HW={str(actual).lower()}")
            else:
                offset = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b),
                              min(len(expected), len(actual)))
                a = f"{expected[offset]:02x}" if offset < len(expected) else "<end>"
                b = f"{actual[offset]:02x}" if offset < len(actual) else "<end>"
                failures.append(f"{field}: SW={len(expected)} bytes HW={len(actual)} bytes; "
                                f"first difference at byte {offset} (0-based): SW={a} HW={b}")
        failed_cases += bool(failures)
        lines.append(f"{'FAIL' if failures else 'PASS'} {prefix}")
        lines.extend(f"  {failure}" for failure in failures)
    total = sum(counts.values())
    summary = (f"Cases: {total}; passed: {total - failed_cases}; failed: {failed_cases}; "
               f"mismatched fields: {failed_fields}\n"
               f"KeyGen: {counts['keygen']}; Sign: {counts['sign']}; Verify: {counts['verify']}")
    return summary, lines, failed_cases


def check_capture(directory, suite='full', board_cycles=None):
    # Keep source and input freshness checks when replaying a capture.
    from prepare_nist import CAPTURE_STEMS, nist_source_token

    def decode(obj):
        if obj.keys() == {'hex_bytes'}:
            return bytes.fromhex(obj['hex_bytes'])
        return obj

    stem = CAPTURE_STEMS[suite]
    manifest = json.loads((directory / f'{stem}_expected.json').read_text(), object_hook=decode)
    if manifest['suite'] != suite:
        raise ValueError('NIST expectations belong to a different suite')
    token, selected = manifest['token'], manifest['rows']
    protocol_rows = selected if suite == 'protocol' else None
    if token != nist_source_token(manifest['operation']):
        raise ValueError('Stale NIST expectations. Regenerate the run with run_uvm.do.')
    inputs = (directory / f'{stem}_inputs.txt').read_bytes()
    if hashlib.sha256(inputs).hexdigest() != manifest['inputs_sha256']:
        raise ValueError('NIST inputs changed after preparation')
    lines = (directory / f'{stem}_outputs.txt').read_text().splitlines()
    if not lines or lines[0] != f'{token} {len(selected)}':
        raise ValueError('NIST capture token or case count mismatch')
    measured_cycles = []
    if board_cycles is not None:
        if lines[1:2] != ['# Board pacing, accepted start to accepted done']:
            raise ValueError('FPGA cycle comparison requires a NIST capture with board pacing')
        input_rows = [line.split() for line in inputs.decode('ascii').splitlines()[1:]
                      if line.strip() and not line.lstrip().startswith('#')]
        if len(input_rows) != len(selected):
            raise ValueError('NIST fixture case count mismatch')
    current=None;seen=0;footer=False;counts=[0,0,0];byte_count=0;verdicts=[0,0];digests=0;resets=errors=encoding_invalid=0
    for line in lines[1:]:
        if not line.strip() or line.lstrip().startswith('#'):
            continue
        a=line.split();tag=a[0]
        if footer:raise ValueError('Main records after footer')
        if tag=='J':
            if current is not None or seen>=len(selected):raise ValueError('Main command order')
            current=selected[seen];c=current['c'];op=current['op'];model=current['model']
            scenario=current.get('scenario',0);abort=current.get('abort',-1)
            if tuple(map(int,a[1:]))!=(seen,op,current['original'],current['p'],current['id']):raise ValueError('Main command identity')
            seen+=1;keys=[bytearray(),bytearray()];signature=bytearray();attempts=0;rejected=set();seen_digest=False
        elif tag=='K':
            if current is None or op!=0:raise ValueError('Unowned main key word')
            kind,index,value,amount,last=int(a[1]),int(a[2]),int(a[3],16),int(a[4]),int(a[5])
            if kind not in (0,1):raise ValueError('Main key type')
            wanted=c['pk'] if kind==0 else c['sk'];have=keys[kind]
            if kind!=(0 if len(keys[0])<len(c['pk']) else 1) or index*8!=len(have) or not 0<amount==min(8,len(wanted)-len(have)):raise ValueError('Main key order/length')
            if value>>(8*amount) or value.to_bytes(8,'little')[:amount]!=wanted[len(have):len(have)+amount] or last!=int(len(have)+amount==len(wanted)):raise ValueError('Main key differs from published NIST bytes')
            have+=value.to_bytes(8,'little')[:amount];byte_count+=amount
        elif tag=='S':
            if current is None or op!=1:raise ValueError('Unowned main signature')
            index,value,amount,last=int(a[1]),int(a[2],16),int(a[3]),int(a[4]);wanted=c['signature']
            if index*8!=len(signature) or not 0<amount==min(8,len(wanted)-len(signature)) or value>>(8*amount) or value.to_bytes(8,'little')[:amount]!=wanted[len(signature):len(signature)+amount] or last!=int(len(signature)+amount==len(wanted)):raise ValueError('Main signature differs from published NIST bytes')
            signature+=value.to_bytes(8,'little')[:amount];byte_count+=amount
        elif tag=='A':
            if current is None or op!=1:raise ValueError('Unowned main Sign challenge')
            attempt,base,length=map(int,a[1:4]);value=int(a[4],16).to_bytes(64,'little')[:length]
            if attempt!=attempts+1 or attempt>model['attempts']:raise ValueError('Main signing attempt sequence')
            step=model['chain'][attempt-1]
            if base!=step['base'] or length!=len(step['digest']) or value!=step['digest']:raise ValueError('Main signing challenge differs from independent arithmetic')
            attempts+=1
        elif tag=='R':
            if current is None or op!=1:raise ValueError('Unowned main rejection')
            attempt,reason,index=map(int,a[1:])
            if attempt!=attempts or attempt in rejected or not 1<=attempt<model['attempts']:raise ValueError('Main rejection sequence')
            step=model['chain'][attempt-1]
            if reason not in step['violations'] or (reason<4 and (not 0<=index<len(step['norms'][reason-1]) or not step['norms'][reason-1][index])) or (reason==4 and sum(step['weights'][:index+1])<=(80,55,75)[current['p']]):raise ValueError('Main rejection lacks mathematical justification')
            rejected.add(attempt)
        elif tag=='C':
            if current is None or op!=2 or c['material'] is None or seen_digest or len(a)!=2 or int(a[1],16)!=int.from_bytes(c['material']['digest'],'little'):raise ValueError('Main Verify equation digest differs from independent arithmetic')
            seen_digest=True;digests+=1
        elif tag=='D':
            if current is None:raise ValueError('Unowned main completion')
            code,stage,detail,accept,reported_attempts,rejections,nonce,cycles=map(int,a[1:])
            if abort>=0:raise ValueError('Reset scenario completed instead of aborting')
            if scenario:
                expected=(2,0,0) if scenario==1 else (1,0,0) if scenario in (2,3,4) else (0,0,0) if scenario==5 else (4,2,2) if scenario in (7,10) else (3,1,3)
                if (code,stage,detail)!=expected or accept or (reported_attempts,rejections,nonce)!=(0,0,0) or any(keys) or signature or attempts or rejected or seen_digest or cycles<=0:
                    raise ValueError('Main protocol error/invalidity or premature crypto output')
                if code:errors+=1
                else:encoding_invalid+=1
                current=None;continue
            if (code,stage,detail)!=(0,0,0) or accept!=(int(c['valid']) if op==2 else 0) or cycles<=0:raise ValueError('Main completion/verdict')
            if op==0 and (keys!=[bytearray(c['pk']),bytearray(c['sk'])] or (reported_attempts,rejections,nonce)!=(0,0,0)):raise ValueError('Incomplete main keypair/foreign Sign counters')
            if op==1 and (signature!=c['signature'] or attempts!=model['attempts'] or rejected!=set(range(1,attempts)) or (reported_attempts,rejections,nonce)!=(attempts,attempts-1,model['next_nonce'])):raise ValueError('Incomplete main signature/retry counters')
            if op==2 and (seen_digest!=(c['material'] is not None) or (reported_attempts,rejections,nonce)!=(0,0,0)):raise ValueError('Main Verify digest/foreign Sign counters')
            if op==2:verdicts[0 if accept else 1]+=1
            if board_cycles is not None:
                operation = ("keygen", "sign", "verify")[op]
                level = (2, 3, 5)[current['p']]
                # Case labels live in the hashed input fixture, not in the
                # expected-results records used for the cryptographic checks.
                label = input_rows[seen - 1][17]
                measured_cycles.append((label, operation, level, cycles))
            counts[op]+=1;current=None
        elif tag=='X':
            if current is None or abort<0 or a!=['X',str(abort)] or seen_digest:raise ValueError('Unexpected main reset')
            if abort==3:
                if op!=0 or len(keys[0])<160 or len(keys[0])>=len(c['pk']) or keys[1]:raise ValueError('Main key-prefix reset target')
            elif abort==7:
                if op!=1 or not 80<=len(signature)<len(c['signature']):raise ValueError('Main signature-prefix reset target')
            elif any(keys) or signature:raise ValueError('Output before requested reset phase')
            resets+=1;current=None
        elif tag=='F':
            if current is not None or seen!=len(selected) or a!=['F',str(len(selected))]:raise ValueError('Incomplete main campaign')
            if protocol_rows is not None and (resets,errors,encoding_invalid,sum(counts))!=(12,29,3,44):raise ValueError('Incomplete main protocol classifications')
            footer=True
        else:raise ValueError('Unknown compact main record')
    if not footer:raise ValueError('Missing compact main footer')
    if protocol_rows is not None:
        print(f'Protocol comparison PASSED: {seen}/{len(selected)} cases checked.')
        print(f'  {errors} command errors, {encoding_invalid} expected invalid results, '
              f'{resets} resets, {sum(counts)} successful recoveries.')
        print(f'  {byte_count:,} key and signature bytes checked.')
    else:
        print(f'NIST comparison PASSED: {seen}/{len(selected)} cases matched.')
        print(f'  KeyGen: {counts[0]} passed | Sign: {counts[1]} passed | Verify: {counts[2]} passed')
        print(f'  {byte_count:,} key and signature bytes matched the published NIST values.')
        print(f'  Verify: {verdicts[0]} valid, {verdicts[1]} invalid, {digests} digests matched.')
    print(f'  Source token: {token}')
    if board_cycles is not None:
        report = 'board_cycle_comparison_diagnostic.csv' if suite == 'diagnostic' else 'board_cycle_comparison.csv'
        compare_board_cycles(board_cycles, measured_cycles, directory / report)


def compare_board_cycles(board_csv, measured_cycles, report):
    board = {}
    with board_csv.open(newline='', encoding='utf-8-sig') as stream:
        for row in csv.DictReader(stream):
            label = row['case']
            cycles = int(row['cycles'])
            if label in board or cycles <= 0:
                raise ValueError(f'Invalid or duplicate FPGA cycle count for {label}')
            board[label] = (row['operation'], int(row['level']), cycles)

    rows = []
    seen = set()
    for label, operation, level, sim_cycles in measured_cycles:
        if label in seen or label not in board or board[label][:2] != (operation, level):
            raise ValueError(f'Missing, duplicate or mismatched FPGA cycle case {label}')
        seen.add(label)
        fpga_cycles = board[label][2]
        rows.append((label, operation, level, sim_cycles, fpga_cycles, sim_cycles - fpga_cycles))

    with report.open('w', newline='', encoding='utf-8') as stream:
        writer = csv.writer(stream)
        writer.writerow(('case', 'operation', 'level', 'questa_cycles', 'fpga_cycles', 'questa_minus_fpga'))
        writer.writerows(rows)
    matched = sum(row[-1] == 0 for row in rows)
    print(f'FPGA cycle comparison: {matched}/{len(rows)} exact matches, {len(rows) - matched} differences.')
    if matched != len(rows):
        label, _, _, sim_cycles, fpga_cycles, delta = max(rows, key=lambda row: abs(row[-1]))
        print(f'  Largest difference: {label}, Questa {sim_cycles:,}, FPGA {fpga_cycles:,} ({delta:+,} cycles).')
    print(f'  Per-case report: {report}')



def fixture_rows(file):
    for line in file:
        line = line.strip()
        if line and not line.startswith('#'):
            yield line.split()


def compare_uvm_keys(directory, basename):
    with (directory / 'uvm_expected.txt').open(encoding='ascii') as expected, (
        directory / f'{basename}_outputs.txt'
    ).open(encoding='ascii') as capture:
        expected_rows, actual_rows = fixture_rows(expected), fixture_rows(capture)
        header = next(expected_rows, [])
        if len(header) != 2 or next(actual_rows, []) != header:
            raise ValueError('UVM capture token or case count mismatch')
        count = int(header[1])
        if count < 1:
            raise ValueError('UVM expected case count must be positive')
        byte_count = 0
        expected_columns = 10 if directory.name == 'KG-A02' else 9
        for case in range(count):
            row = next(expected_rows, [])
            if len(row) != expected_columns or int(row[0]) != case:
                raise ValueError(f'UVM expected row missing or out of order at case {case}')
            captured_keys = [bytearray(), bytearray()]
            for key_type, field in enumerate(('public key', 'secret key')):
                key_hex = row[5 + key_type]
                key = b'' if key_hex == '-' else bytes.fromhex(key_hex)
                for offset in range(0, len(key), 8):
                    word_index = offset // 8
                    wanted = key[offset:offset + 8]
                    actual = next(actual_rows, [])
                    location = f'{row[8]} (case {case}), {field}, word {word_index}'
                    if (len(actual) != 6 or actual[0] != 'K' or
                            list(map(int, actual[1:4])) != [case, key_type, word_index] or
                            int(actual[5]) != len(wanted) or len(actual[4]) != 16):
                        raise ValueError(f'{location}: missing or malformed word')
                    data = bytes.fromhex(actual[4])[::-1]
                    if data[:len(wanted)] != wanted:
                        raise ValueError(f'{location}: expected {wanted.hex()}, '
                                         f'captured {data[:len(wanted)].hex()}')
                    if any(data[len(wanted):]):
                        raise ValueError(f'{location}: nonzero bytes outside the valid part of the word')
                    captured_keys[key_type].extend(data[:len(wanted)])
                    byte_count += len(wanted)
            # KG-P07: Hash the transferred bytes and compare to tr in the
            # captured secret key after rho and K (64 bytes in total).
            if directory.name == 'KG-P07':
                public_key, secret_key = captured_keys
                if not public_key or len(secret_key) < 128 or (
                        hashlib.shake_256(public_key).digest(64) != secret_key[64:128]):
                    raise ValueError(f'KG-P07 case {case}: SHAKE256(public key) did not match tr')
            if next(actual_rows, []) != ['D', str(case)]:
                raise ValueError(f'UVM capture missing checked retirement for case {case}')
        if next(expected_rows, None) is not None or next(actual_rows, None) is not None:
            raise ValueError('Extra records after the last UVM case')
        if directory.name == 'KG-P07':
            print(f'KG-P07 HASH PASS: {count}/{count} captured public-key digests matched tr.')
        return count, byte_count


# SG-P01 BEGIN: Decode the signature fields after checking the output word sequence.
def compare_signature_fields(level, signature, expected):
    from prepare_nist import verify_unpack_math

    k, l = ((4, 4), (6, 5), (8, 7))[level]
    ctilde_bytes = (32, 48, 64)[level]
    poly_bytes = 256 * (18 if level == 0 else 20) // 8
    hint_bytes = (80, 55, 75)[level] + k
    length = ctilde_bytes + l * poly_bytes + hint_bytes
    if len(signature) != length or len(expected) != length:
        raise ValueError('Signature length does not match the field boundaries')
    ctilde, z, hint, bad_norm = verify_unpack_math(1, level, signature)
    ref_ctilde, ref_z, ref_hint, ref_bad_norm = verify_unpack_math(1, level, expected)
    if ctilde != ref_ctilde or hint is None or ref_hint is None or bad_norm or ref_bad_norm:
        raise ValueError('Challenge digest, norm, or canonical hint encoding failed')
    for name, actual, reference, count in (('z', z, ref_z, l), ('hint', hint, ref_hint, k)):
        for poly in range(count):
            start = 256 * poly
            if actual[start:start + 256] != reference[start:start + 256]:
                raise ValueError(f'Wrong {name} polynomial {poly}')
# SG-P01 END


# SG-C04 / SG-P01 BEGIN: Reconstruct the exact transferred signature from the DUT.
def verify_uvm_signatures(directory, basename):
    from prepare_nist import verify_equation_material

    field_check = directory.name == 'SG-P01'
    with (directory / 'uvm_inputs.txt').open(encoding='ascii') as inputs, (
        directory / 'uvm_expected.txt'
    ).open(encoding='ascii') as expected, (
        directory / f'{basename}_outputs.txt'
    ).open(encoding='ascii') as capture:
        input_rows, expected_rows, actual_rows = map(fixture_rows, (inputs, expected, capture))
        header = next(input_rows, [])
        if len(header) != 2 or next(expected_rows, []) != header or next(actual_rows, []) != header:
            raise ValueError('UVM inputs, expectations, and capture must have matching headers')
        count = int(header[1])
        if count < 1:
            raise ValueError('UVM expected case count must be positive')
        byte_count = 0
        for case in range(count):
            command, answer = next(input_rows, []), next(expected_rows, [])
            if (len(command) != (15 if field_check else 14) or len(answer) != 10 or
                    command[0] != str(case) or command[1] != '1' or answer[0] != str(case)):
                raise ValueError(f'Case {case} has a missing or malformed fixture row')
            level, ctx_len, msg_len, sig_len = map(int, (command[2], *command[4:7]))
            body = bytes.fromhex(command[13])
            if len(body) != ctx_len + msg_len or level not in (0, 1, 2):
                raise ValueError(f'Case {case} has an invalid message length or level')
            signature = bytearray()
            for offset in range(0, sig_len, 8):
                word = next(actual_rows, [])
                length = min(8, sig_len - offset)
                if (len(word) != 6 or word[:3] != ['S', str(case), str(offset // 8)] or
                        len(word[3]) != 16 or int(word[4]) != length or
                        int(word[5]) != (offset + length == sig_len)):
                    raise ValueError(f'Case {case} has a missing or malformed signature word at byte {offset}')
                signature.extend(bytes.fromhex(word[3])[::-1][:length])
            if next(actual_rows, []) != ['D', str(case)]:
                raise ValueError(f'Case {case} is missing a checked retirement')
            if field_check:
                compare_signature_fields(level, bytes(signature), bytes.fromhex(answer[7]))
            else:
                public_key = bytes.fromhex(answer[9])
                if len(public_key) != 1312 + 640 * level:
                    raise ValueError(f'Case {case} has an invalid public-key length')
                digest = verify_equation_material(level, public_key, bytes(signature),
                                                  body[:ctx_len], body[ctx_len:])
                if not digest['accept']:
                    raise ValueError(f'Case {case}: independent verification rejected the captured signature')
            byte_count += sig_len
        if any(next(rows, None) is not None for rows in (input_rows, expected_rows, actual_rows)):
            raise ValueError('Extra UVM data after the last signature')
    return count, byte_count
# SG-C04 / SG-P01 END


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sw", type=Path, help="Software output text file")
    parser.add_argument("--hw", type=Path, help="Hardware output text file")
    parser.add_argument("--operation", choices=["all", *FIELDS], default="all",
                        help="Compare all cases present (default), or select one operation")
    parser.add_argument("--report", type=Path, default=Path("comparison_hw_sw.txt"))
    parser.add_argument("--capture-dir", type=Path, help="Check the detailed NIST RTL capture")
    parser.add_argument("--board-cycles", type=Path, help="Compare a board-paced NIST capture to an FPGA cycle CSV")
    parser.add_argument("--uvm-dir", type=Path, nargs="+", help="Check one or more UVM test folders")
    parser.add_argument("--uvm-basename", choices=("uvm", "uvm_negative"), default="uvm")
    parser.add_argument("--suite", choices=("full", "diagnostic", "protocol"), default="full",
                        help="Select the detailed capture in the shared NIST folder")
    args = parser.parse_args()
    modes = sum((args.capture_dir is not None, args.uvm_dir is not None,
                 args.sw is not None or args.hw is not None))
    if modes != 1 or (args.sw is None) != (args.hw is None):
        parser.error("Select --capture-dir, --uvm-dir, or both --sw and --hw")
    if args.board_cycles is not None and (args.capture_dir is None or args.suite == 'protocol'):
        parser.error("--board-cycles requires a full or diagnostic NIST capture")
    try:
        if args.uvm_dir is not None:
            results = []
            for directory in args.uvm_dir:
                try:
                    if directory.name in ('SG-C04', 'SG-P01'):
                        count, byte_count = verify_uvm_signatures(directory, args.uvm_basename)
                    else:
                        count, byte_count = compare_uvm_keys(directory, args.uvm_basename)
                except (OSError, ValueError) as error:
                    raise ValueError(f'{directory.name}: {error}') from error
                results.append((directory, count, byte_count))
            for directory, count, byte_count in results:
                if directory.name == 'SG-P01':
                    print(f'SG-P01 DECODE PASS: {count}/{count} captured signatures decoded and compared '
                          f'({byte_count:,} bytes).')
                    continue
                if directory.name == 'SG-C04':
                    print(f'SG-C04 VERIFY PASS: {count}/{count} captured signatures accepted '
                          f'by independent verification ({byte_count:,} bytes).')
                    continue
                print(f'{directory.name} PASS   {count}/{count} cases checked, '
                      f'{byte_count:,} key bytes matched')
            total = sum(count for _, count, _ in results)
            test_label = 'test' if len(results) == 1 else 'tests'
            print(f'UVM PASS      {len(results)} {test_label} passed, {total} cases checked')
            return 0
        if args.capture_dir is not None:
            check_capture(args.capture_dir, args.suite, args.board_cycles)
            return 0
        if args.report.resolve() in (args.sw.resolve(), args.hw.resolve()):
            raise ValueError("Report must not overwrite an input file")
        sw = read_cases(args.sw, args.operation)
        hw = read_cases(args.hw, args.operation)
        if not sw and not hw:
            raise ValueError(f"No {args.operation} cases found in either file")
        summary, lines, failures = compare(sw, hw)
        args.report.write_text(f"SW: {args.sw.resolve()}\nHW: {args.hw.resolve()}\n"
                               f"Operation: {args.operation}\n{summary}\n\n" +
                               "\n".join(lines) + "\n", encoding="utf-8")
        print(summary)
        for line in lines:
            if line.startswith(("FAIL", "  ")):
                print(line)
        print("Report:", args.report.resolve())
        return 1 if failures else 0
    except (OSError, ValueError, KeyError, IndexError, TypeError, OverflowError) as error:
        print("ERROR:", error)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
