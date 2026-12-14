"""Recheck saved evidence before creating Chapter 5 exhibits. No new simulations."""
from metrics4 import *
from collections import Counter
import zipfile
v=repo/'docs/dilithium_docs/verification'
z=d.parent/'uvm'
def read(p):
 b=p.read_bytes()
 return b.decode('utf16' if b[:2]==b'\xff\xfe' else 'utf-8-sig',errors='replace')
def csvrows(p):return list(csv.DictReader(read(p).splitlines()))
plan={l[3:9]:l for l in read(v/'COVERAGE.md').splitlines() if re.match(r'^\| \[(KG|SG|VF)-\w\d\d\]',l)}
done=[t for t,l in plan.items() if 'Pending' not in l and t!='SG-C01' and 'Partial' not in l]
assert len(plan)==219 and len(done)==76
print(Counter(t[:2] for t in plan),Counter(t[:2] for t in done))
evidence=[]
dirs={a.parent.name:a.parent for a in (repo/l.split('file ')[1] for l in read(z/'current_coverage/merge.log').splitlines() if l.startswith('Merging file'))}
for t in done+['VF-A02']:
 p=dirs.get(t,z/t)
 if not p.exists():p=d.parent/'timing_focus'/'uvm'/t
 rec=p/'uvm_checked.csv'
 if not rec.exists() or not csvrows(rec):
  rec=(z/'KG-C09_KG-A01_KG-A02' if t in ['KG-C09','KG-A01','KG-A02'] else p)/'uvm_batch.log'
 assert rec.exists() and ('PASS' in read(rec) if rec.suffix=='.log' else len(csvrows(rec))>0),t
 evidence.append(rec)
merged=[repo/l.split('file ')[1] for l in read(z/'current_coverage/merge.log').splitlines() if l.startswith('Merging file')]
assert len(merged)==len(set(p.parent.name for p in merged))==28
totals=Counter();aborts=Counter();codes=Counter()
for p in merged:
 assert p.exists()
 folder=p.parent
 name=folder.name
 rec=folder/'uvm_checked.csv'
 rows=csvrows(rec)
 total=int(read(folder/'uvm_inputs.txt').split()[1])
 totals[name[:2]]+=len(rows);aborts[name[:2]]+=total-len(rows)
 codes.update(q['code'] for q in rows)
 evidence += [rec,folder/'uvm_inputs.txt']
print(totals,aborts,codes)
report=read(z/'current_coverage/uvm_functional.rpt')
groups={}
for g,a1,a2 in re.findall(r'(?m)^ TYPE /dilithium_uvm_pkg/(\S+)[^\n]*\n(?:[^\n]*%\S*.*\n)?    covered/total bins:\s+(\d+)\s+(\d+)',report):
 groups[g.split('/')[-1]]=(int(a1),int(a2))
print(groups)
general=['operation','command','outcome','transport','tail','retry','sequence','memory','reset']
shared=[groups[n+'_cg'] for n in general]
assert [sum(s) for s in zip(*shared)]==[124,170]
assert [sum(s) for s in zip(*groups.values())]==[445,491]
for fld in (repo/'NIST').glob('ML-DSA*'):
 prov=json.loads(read(fld/'provenance.json'));print(fld.name,prov['commit'])
 obj=json.loads(read(fld/'prompt.json'))
 print(Counter((g.get('signatureInterface'),g.get('deterministic'),g.get('preHash'),g.get('externalMu')) for g in obj['testGroups']))
for n in (2,3,5):
 q=[c for c in cases if c[1]==n and c[2]==2]
 print(n,len(q),sum(c[4] for c in q),sum(c[8] for c in q))
p=z/'KG-C01'
words=[l.split() for l in data(p/'uvm_outputs.txt') if l.startswith('K 0 ')]
assert len(words)==484 and words[0][4]=='f239ec0e6f80890b'
for typ in (0,1):
 assert b''.join(int(w[4],16).to_bytes(8,'little') for w in words if int(w[2])==typ)==bytes.fromhex(data(p/'uvm_expected.txt')[1].split()[5+typ])
for i in (2,3):
 text=read(z/f'SG-R0{i}'/'uvm_outputs.txt')
 reasons=[int(x[-1]) for x in text.splitlines() if x.startswith('R ')]
 print(i,Counter(reasons))
 assert len(reasons)==(4 if i==2 else 64)
lats=csvrows(z/'SG-P07/uvm_latency.csv')
for i,row in enumerate(lats):
 assert int(row['latency_to_valid_cycles'])-int(lats[i-i%4]['latency_to_valid_cycles'])==int(row['output_wait'])
with (r/'evidence5.sha256').open('w',encoding='utf8') as fp:
 for p in sorted(set(evidence+[z/'current_coverage/merge.log',z/'current_coverage/uvm_functional.rpt',v/'COVERAGE.md',m/'timeline.txt',z/'SG-P07/uvm_latency.csv',z/'SG-R02/uvm_outputs.txt',z/'SG-R03/uvm_outputs.txt',p/'uvm_outputs.txt',p/'uvm_expected.txt']+list((repo/'tb_uvm/tb_uvm_dilithium').glob('*.sv')))):
  print(sha(p),p.relative_to(repo),file=fp)
