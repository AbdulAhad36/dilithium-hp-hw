"""Chapter 4. Reconcile the saved workload against newly prepared data. No capture is modified."""
from pathlib import Path
from statistics import mean,median
import hashlib,json,csv,re
r=Path(__file__).resolve().parent
repo=r.parents[3]
d=repo/'sim/dilithium/results/NIST_board_match'
m=r/'measure'
b=repo/'FPGA/Quartus/cyclone_v/output_files'
fit=repo/'sim/dilithium/work_guard/clock_460_screen/local_control_screen/timing_closure'
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def data(f):return [l.strip() for l in f.read_text().splitlines() if l.strip() and not l.startswith('#')]
a=json.loads((d/'main_expected.json').read_text())
new=json.loads((m/'reference/main_expected.json').read_text())
assert a['inputs_sha256']==sha(d/'main_inputs.txt')
assert a['rows']==new['rows'] and data(d/'main_inputs.txt')[1:]==data(m/'reference/main_inputs.txt')[1:]
inp=[l.split() for l in data(d/'main_inputs.txt')[1:]]
lines=data(d/'main_outputs.txt')
assert lines[0]==data(d/'main_inputs.txt')[0]==a['token']+' 345' and lines[-1]=='F 345'
cases=[]
board={row['case']:row for row in csv.DictReader((b/'board_cycles_full.csv').open(encoding='utf-8-sig'))}
assert len(board)==345
count=dig=0
for s in lines[1:-1]:
 t,*v=s.split()
 if t=='J':
  i=len(cases)
  row=a['rows'][i]; c=row['c']; model=row['model'];name=inp[i][-2]
  assert list(map(int,v))==list(map(int,inp[i][:5]))==[i,row['op'],row['original'],row['p'],row['id']]
  buf=[bytearray() for _ in range(3)]; attempts=[];rej=[];digest=False
 elif t in 'KS':
  z=int(v.pop(0)) if t=='K' else 2
  idx,w,size,last=v
  expected=bytes.fromhex(c[['pk','sk','signature'][z]]['hex_bytes'])
  assert int(idx)*8==len(buf[z]) and int(size)==min(8,len(expected)-len(buf[z]))
  buf[z]+=int(w,16).to_bytes(8,'little')[:int(size)]
  assert int(last)==int(len(buf[z])==len(expected))
  count+=int(size)
 elif t=='A':
  item=model['chain'][len(attempts)]
  assert int(v[0])==len(attempts)+1 and int(v[1])==item['base'] and int(v[3],16).to_bytes(64,'little')[:int(v[2])]==bytes.fromhex(item['digest']['hex_bytes'])
  attempts.append(int(v[1]))
 elif t=='R':
  assert int(v[0])==len(attempts) and int(v[1]) in item['violations']
  rej.append(tuple(map(int,v)))
 elif t=='C':
  assert not digest and int(v[0],16)==int.from_bytes(bytes.fromhex(c['material']['digest']['hex_bytes']),'little')
  digest=True;dig+=1
 elif t=='D':
  code,st,det,acc,att,rejs,nonce,cyc=map(int,v)
  assert (code,st,det)==(0,0,0) and acc==c.get('valid',0)
  assert att==len(attempts) and rejs==len(rej)
  op=row['op']
  for z in ((0,1),(2,),())[op]:assert buf[z]==bytes.fromhex(c[['pk','sk','signature'][z]]['hex_bytes'])
  if op==1:assert att==model['attempts'] and rejs==att-1
  if op==2:assert digest==(c['material'] is not None)
  boardrow=board[name]
  n=(2,3,5)[row['p']]
  assert n==int(boardrow['level'])
  cases.append((name,n,op,cyc,acc,att,int(boardrow['cycles']),float(boardrow['usb_ms']),digest,int(inp[i][6]),rej))
 else:raise Exception(t)
assert len(cases)==len(set(x[0] for x in cases))==345 and count==1054960 and dig==70
for i,line in enumerate(data(d/'cycles.txt')):
 v=[s.strip() for s in line.split('|')]
 assert [str(i),cases[i][0],str(cases[i][1]),['keygen','sign','verify'][cases[i][2]],str(cases[i][3])]==v
# Reconcile the three archived signing schedules without treating a simulated
# controller trace as on-board instrumentation.
sign_runs=repo/'sim/dilithium/work_guard/sign_schedule'
profiles=[sign_runs/(x+'.log') for x in ['board_paced_audit','row_overlap_combined','packed_challenge_matrix_prefetch']]
signs={c[0]:c for c in cases if c[2]==1}
assert [sum(c[6]-c[3] for c in signs.values() if c[1]==n) for n in [2,3,5]]==[116156,157508,95202]
assert len(signs)==180 and all(c[6]>c[3] for c in signs.values())
panels=[]
for path in profiles:
 report=path.read_text()
 assert 'NIST comparison PASSED' in report
 rows=re.findall(r'SIGN_PROFILE case=(\d+) label=(\S+) level=\d+ cycles=(\d+) .*?attempts=(\d+)',report)
 group={}
 for i,key,total,tries in rows:
  assert key in signs and int(tries)==signs[key][5] and key not in group
  states=dict((s,int(v)) for s,v in re.findall(r'SIGN_STATE case='+i+r' state=(\w+) clocks=(\d+)',report))
  assert sum(states.values())+1==int(total)
  group[key]=(int(total),states)
 assert len(group)==9
 panels.append(group)
before,overlap,after=panels
assert before.keys()==overlap.keys()==after.keys()
assert [n for n in before if before[n][0]!=signs[n][6]]==['sign_L3_tg3_tc31']
assert all(after[n][0]==signs[n][3] for n in after)
key='sign_L3_tg3_tc41'
assert signs[key][5]==1
for group,expected in zip(panels,[(512,454,1390,18420),(94,454,1391,18003),(94,338,1391,17887)]):
 total,states=group[key]
 assert (states['DECOMP_CMD']+states['DECOMP_RUN'],states['CHAL_WAIT'],states['Y_NTT_RUN'],total)==expected
 assert total-sum(expected[:3])==16064
log=(m/'profile.log').read_text()
diag=[(t[0],*map(int,t[1:])) for t in (l.split() for l in re.findall('COMPARE_BLOCK_CLOCKS (.*)',log))]
assert len(diag)==15 and all(next(x[3] for x in cases if x[0]==v[0])==v[1] for v in diag)
traces=[[] for _ in diag]
for l in data(m/'timeline.txt'):
 i,t,bits=l.split(); trace=traces[int(i)]
 if not trace and int(t)!=1:
  assert int(t)==diag[int(i)-1][1]+1 and bits=='00000000'
  continue # one idle retirement edge after done, before the next start
 assert len(trace)+1==int(t) and len(bits)==8
 trace.append(list(map(int,bits)))
for t,v in zip(traces,diag):
 assert len(t)+1==v[1] and (sum(any(a[:2]) for a in t),*(sum(a[i] for a in t) for i in (3,2,4)))==v[2:]
if __name__=='__main__':
 print('bytes, digests, cycles, board',count,dig,sum(x[3] for x in cases),sum(x[6] for x in cases))
 for n in (2,3,5):
  for o in (0,1,2):
   g=[x for x in cases if x[1:3]==(n,o)]
   print(n,o,len(g),'msg',min(x[9] for x in g),max(x[9] for x in g),'mean min max board usb(ms) attempts(mean,max) diff')
   print(round(mean(x[3] for x in g),3),min(x[3] for x in g),max(x[3] for x in g),round(mean(x[6] for x in g),3),round(mean(x[7] for x in g),2),mean(x[5] for x in g),max(x[5] for x in g),sum(x[3]!=x[6] for x in g))
   if o==1:print('fastest',min(g,key=lambda x:x[3]),'retry',next(x for x in g if x[5]==2))
   if o==2:
    for filt in (lambda x:x[4],lambda x:not x[4] and x[8],lambda x:not x[8]):
     q=[x[3] for x in g if filt(x)];print(len(q),round(mean(q),2) if q else '-')
 for mode in range(4):
  a1=list(map(int,re.findall(f'COMPARE_SAMPLER_JOB mode={mode} clocks=(\\d+)',log)))
  print('sampler',mode,len(a1),min(a1),median(a1),max(a1))
 for i in (0,1,2,7):
  t=traces[i];print(i,'both hash cores, hash and ntt, process and ntt, first/last key',sum(all(x[:2]) for x in t),sum(x[3] and any(x[:2]) for x in t),sum(x[3]*x[4] for x in t),[j+1 for j,x in enumerate(t) if x[5]][:1],[j+1 for j,x in enumerate(t) if x[5]][-1:])
 with (m/'data.sha256').open('w') as f:
  for p in [d/k for k in ['cycles.txt','main_outputs.txt','main_inputs.txt','main_expected.json']]+[b/k for k in ['board_cycles_full.csv','dilithium_jtag.fit.rpt','dilithium_jtag.sta.rpt','dilithium_jtag.asm.rpt']]+list(fit.glob('*.rpt'))+[fit/'closure.log',fit/'dilithium_post_route.dcp',m/'profile.log',m/'timeline.txt',m/'reference/main_expected.json']:
   print(sha(p),p.relative_to(repo),file=f)
