"""Prepare published NIST inputs and expectations for the full capture and KG-C01.
"""
import argparse
import hashlib
import importlib.util
import json


from functools import lru_cache
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def bench_path(name):
    """Resolve reusable focused tests and oracles after verification cleanup."""
    base=ROOT/'tb/tb_dilithium'
    for folder in (base,base/'unit',base/'reference',base/'reference/legacy',base/'support'):
        candidate=folder/name
        if candidate.is_file():return candidate
    raise FileNotFoundError('Missing focused bench/reference: '+name)


NIST_KEYGEN = ROOT / 'NIST/ML-DSA-keyGen-FIPS204'


NIST_SIGN = ROOT / 'NIST/ML-DSA-sigGen-FIPS204'
NIST_VERIFY = ROOT / 'NIST/ML-DSA-sigVer-FIPS204'
NIST_VECTOR_FILES = ('prompt.json', 'expectedResults.json')
REF = ROOT / 'FIPS204_SAMPLER/sampler_vectors.py'
spec = importlib.util.spec_from_file_location('sampler_reference', REF)
reference = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reference)
NTT_REF = ROOT / 'FIPS204_NTT/ntt_vectors.py'
ntt_spec = importlib.util.spec_from_file_location('ntt_reference', NTT_REF)
ntt_reference = importlib.util.module_from_spec(ntt_spec)
ntt_spec.loader.exec_module(ntt_reference)


def mathematical_decompose(a,p):
    gamma=95232 if p==0 else 261888
    high=(a+gamma-1)//(2*gamma)
    return (0,a-8380417) if high==(8380416//(2*gamma)) else (high,a-high*2*gamma)


@lru_cache(maxsize=1)
def nist_keygen_cases(require_original_count=True):
    """Join official seeds and published keys by (tgId,tcId);never synthesize expected keys."""
    # Working vector files may be edited; saved provenance is informational.
    objects={}
    for name in NIST_VECTOR_FILES:
        obj=json.loads((NIST_KEYGEN/name).read_text(encoding='utf-8-sig'))
        if (obj['algorithm'],obj['mode'],obj['revision'],obj['vsId'])!=('ML-DSA','keyGen','FIPS204',42):
            raise ValueError('Wrong NIST algorithm/revision/vector set')
        objects[name]=obj
    expected={}
    for group in objects['expectedResults.json']['testGroups']:
        for test in group['tests']:
            key=(group['tgId'],test['tcId'])
            if key in expected:raise ValueError('Duplicate NIST expected case')
            expected[key]=(bytes.fromhex(test['pk']),bytes.fromhex(test['sk']))
    result=[];seen=set();counts=[0,0,0]
    for group in objects['prompt.json']['testGroups']:
        if group['testType']!='AFT':raise ValueError('Unsupported NIST test type')
        p=('ML-DSA-44','ML-DSA-65','ML-DSA-87').index(group['parameterSet'])
        for test in group['tests']:
            key=(group['tgId'],test['tcId'])
            if key in seen or key not in expected:raise ValueError('NIST input/expected identity mismatch')
            seen.add(key);xi=bytes.fromhex(test['seed']);pk,sk=expected[key]
            if len(xi)!=32 or (len(pk),len(sk))!=((1312,2560),(1952,4032),(2592,4896))[p]:
                raise ValueError('NIST seed/key lengths')
            if pk[:32]!=sk[:32] or hashlib.shake_256(pk).digest(64)!=sk[64:128]:
                raise ValueError('NIST published seed/hash binding')
            i=len(result);counts[p]+=1
            result.append(dict(i=i,op=0,p=p,id=(65500+i)&65535,abort=-1,code=0,
                               xi=xi,pk=pk,sk=sk,tg=key[0],tc=key[1]))
    if seen!=set(expected) or not all(counts) or (require_original_count and counts!=[25,25,25]):
        raise ValueError('Incomplete NIST KeyGen corpus')
    return result


def decode_key_math(sk,p,limit=None):
    """Integer bit slicing,independent of the RTL reservoir/FSM."""
    k,l=((4,4),(6,5),(8,7))[p];eta=4 if p==1 else 2
    offset=128;result=[]
    for section,polys in enumerate((l,k,k)):
        width=13 if section==2 else 4 if eta==4 else 3;size=32*width
        for poly in range(polys):
            packed=int.from_bytes(sk[offset:offset+size],'little')
            for index in range(256):
                end=8*offset+(index+1)*width
                if limit is not None and end>limit*8:return result,None
                raw=(packed>>(width*index))&((1<<width)-1);center=4096 if section==2 else eta
                result.append((section,poly,index,(center-raw)%8380417,int(index==255),int(section==2 and poly==k-1 and index==255),end,raw<=2*eta or section==2))
            offset+=size
    assert offset==len(sk)
    return result,None


@lru_cache(maxsize=1)
def nist_verify_corpus(include_internal=False):
    objects={}
    for name in NIST_VECTOR_FILES:
        obj=json.loads((NIST_VERIFY/name).read_text(encoding='utf-8-sig'))
        if (obj['algorithm'],obj['mode'],obj['revision'],obj['vsId'])!=('ML-DSA','sigVer','FIPS204',42):
            raise ValueError('NIST Verify metadata')
        objects[name]=obj
    expected={}
    for g in objects['expectedResults.json']['testGroups']:
        for t in g['tests']:
            key=(g['tgId'],t['tcId'])
            if key in expected or type(t['testPassed']) is not bool:raise ValueError('NIST Verify duplicate/verdict')
            expected[key]=t['testPassed']
    seen=set();rows=[];counts=[0]*3;reasons={};audit=['tgId,tcId,parameterSet,selection,official_testPassed']
    for g in objects['prompt.json']['testGroups']:
        if g['testType']!='AFT' or len(g['tests'])!=15:raise ValueError('NIST Verify group')
        p=('ML-DSA-44','ML-DSA-65','ML-DSA-87').index(g['parameterSet'])
        reason=('selected' if g.get('preHash')=='pure' else 'unsupported_prehash') if g['signatureInterface']=='external' else (
            'unsupported_external_mu' if g.get('externalMu') is True else 'unsupported_internal_message_API')
        if include_internal and g['signatureInterface']=='internal' and g.get('externalMu') is False:reason='selected'
        for t in g['tests']:
            key=(g['tgId'],t['tcId'])
            if key in seen or (reason=='selected' and key not in expected):raise ValueError('NIST Verify input/verdict identity')
            seen.add(key);reasons[reason]=reasons.get(reason,0)+1;audit.append(','.join(map(str,[*key,g['parameterSet'],reason,int(expected[key]) if key in expected else ''])))
            if reason!='selected':continue
            pk=bytes.fromhex(t['pk']);sig=bytes.fromhex(t['signature']);ctx=bytes.fromhex(t.get('context',''));msg=bytes.fromhex(t['message'])
            if len(pk)!=(1312,1952,2592)[p] or len(sig)!=(2420,3309,4627)[p] or len(ctx)>255 or (64 if g['signatureInterface']=='internal' else 66)+len(ctx)+len(msg)>65535:raise ValueError('NIST Verify lengths')
            rows.append(dict(p=p,pk=pk,sig=sig,ctx=ctx,msg=msg,tg=key[0],tc=key[1],valid=expected[key],internal=g['signatureInterface']=='internal'));counts[p]+=1
    if not set(expected).issubset(seen) or counts!=[30 if include_internal else 15]*3:
        raise ValueError('NIST Verify audit coverage')
    return rows,'\n'.join(audit)+'\n'


def verify_unpack_math(kind,p,data):
    """Whole-frame integer slicing + literal sparse-index canonical rules."""
    k,l=((4,4),(6,5),(8,7))[p];width=10 if kind==0 else 18 if p==0 else 20
    header=data[:32 if kind==0 else (32,48,64)[p]]
    count=256*(k if kind==0 else l);packed=int.from_bytes(data[len(header):len(header)+count*width//8],'little')
    raw=[(packed>>(j*width))&((1<<width)-1) for j in range(count)]
    if kind==0:return header,[v<<13 for v in raw],[],False
    gamma=(131072,524288,524288)[p];bound=gamma-(78,196,120)[p]
    z=[(gamma-v)%8380417 for v in raw];bad_norm=any(min(v,8380417-v)>=bound for v in z)
    omega=(80,55,75)[p];suffix=data[-omega-k:];h=[];pos=0
    for poly in range(k):
        end=suffix[omega+poly]
        if not pos<=end<=omega or any(suffix[j]<=suffix[j-1] for j in range(pos+1,end)):return header,z,None,bad_norm
        indices=set(suffix[pos:end]);h.extend(int(j in indices) for j in range(256));pos=end
    if any(suffix[pos:omega]):return header,z,None,bad_norm
    return header,z,h,bad_norm


@lru_cache(maxsize=None)
def verify_math_material(p,pk,sig,ctx,msg,internal=False):
    rho,t1,_,_=verify_unpack_math(0,p,pk);ctilde,z,h,norm=verify_unpack_math(1,p,sig)
    if h is None or norm:raise ValueError('Verify math requires structurally valid upstream context')
    tr=hashlib.shake_256(pk).digest(64);formatted=tr+(b'' if internal else b'\0'+bytes([len(ctx)]))+ctx+msg
    mu=hashlib.shake_256(formatted).digest(64);c=reference.sample(3,p,hashlib.shake_256(ctilde).digest(4096))[0]
    raw=[t1[j:j+256] for j in range(0,len(t1),256)]+[z[j:j+256] for j in range(0,len(z),256)]+[h[j:j+256] for j in range(0,len(h),256)]
    return dict(rho=rho,ctilde=ctilde,tr=tr,mu=mu,formatted=formatted,c=c,raw=raw,
                t1hat=[ntt_reference.forward(t1[j:j+256]) for j in range(0,len(t1),256)],
                zhat=[ntt_reference.forward(z[j:j+256]) for j in range(0,len(z),256)],chat=ntt_reference.forward(c))


def use_hint_math(p,a,h):
    if p==3 or a>=8380417 or h>1:return 1,0
    high,low=mathematical_decompose(a,p)
    return 0,high if not h else (high+(1 if low>0 else -1))%(44 if p==0 else 16)


@lru_cache(maxsize=None)
def verify_equation_material(p,pk,sig,ctx,msg,internal=False):
    data=verify_math_material(p,pk,sig,ctx,msg,internal=internal);k,l=((4,4),(6,5),(8,7))[p];q=8380417
    matrix=[[reference.sample(0,p,hashlib.shake_128(data['rho']+bytes([j,r])).digest(4096))[0] for j in range(l)] for r in range(k)]
    spectra=[];w=[];high=[];packed=b'';width=6 if p==0 else 4
    for r in range(k):
        a=[(sum(matrix[r][j][n]*data['zhat'][j][n] for j in range(l))-data['chat'][n]*data['t1hat'][r][n])%q for n in range(256)]
        spectra.append(a);poly=ntt_reference.inverse(a);w.append(poly)
        h=data['raw'][k+l+r];hi=[use_hint_math(p,v,bit)[1] for v,bit in zip(poly,h,strict=True)];high.append(hi)
        packed+=sum(v<<(width*j) for j,v in enumerate(hi)).to_bytes(width*32,'little')
    digest=hashlib.shake_256(data['mu']+packed).digest((32,48,64)[p])
    return dict(**data,matrix=matrix,spectra=spectra,w=w,high=high,packed=packed,digest=digest,accept=digest==data['ctilde'])


@lru_cache(maxsize=1)
def nist_sign_corpus(include_internal=False):
    """Audit all360 original cases; select only supported external pure signing.

    ACVP 'external' means the public Sign API, NOT externally supplied mu.
    Deterministic signing supplies all-zero rnd; randomized signing uses the
    original prompt's rnd. Expected bytes always come from NIST, never C/RTL.
    """
    objects={}
    for name in NIST_VECTOR_FILES:
        obj=json.loads((NIST_SIGN/name).read_text(encoding='utf-8-sig'))
        if (obj['algorithm'],obj['mode'],obj['revision'],obj['vsId'],obj['isSample'])!=('ML-DSA','sigGen','FIPS204',42,False):
            raise ValueError('Wrong NIST Sign metadata')
        objects[name]=obj
    expected={}
    for g in objects['expectedResults.json']['testGroups']:
        for t in g['tests']:
            key=(g['tgId'],t['tcId'])
            if key in expected:raise ValueError('Duplicate NIST Sign expected case')
            expected[key]=bytes.fromhex(t['signature'])
    result=[];seen=set();counts=[[0,0] for _ in range(3)];reasons={}
    audit=['tgId,tcId,parameterSet,deterministic,signatureInterface,preHash,externalMu,message_bytes,context_bytes,selection']
    groups=objects['prompt.json']['testGroups']
    for g in groups:
        if g['testType']!='AFT' or type(g['deterministic']) is not bool or len(g['tests'])!=15:
            raise ValueError('NIST Sign group schema')
        p=('ML-DSA-44','ML-DSA-65','ML-DSA-87').index(g['parameterSet'])
        if g['signatureInterface']=='external':
            if g.get('preHash') not in ('pure','preHash'):raise ValueError('Unknown NIST prehash mode')
            reason='selected' if g['preHash']=='pure' else 'unsupported_prehash'
        elif g['signatureInterface']=='internal' and type(g.get('externalMu')) is bool:
            reason='unsupported_external_mu' if g['externalMu'] else 'unsupported_internal_message_API'
        else:raise ValueError('Unknown NIST signing interface')
        if include_internal and g['signatureInterface']=='internal' and g.get('externalMu') is False:reason='selected'
        for t in g['tests']:
            key=(g['tgId'],t['tcId'])
            if key in seen or key not in expected:raise ValueError('NIST Sign input/answer identity')
            seen.add(key);sig=expected[key];sk=bytes.fromhex(t['sk'])
            if (len(sk),len(sig))!=((2560,2420),(4032,3309),(4896,4627))[p]:raise ValueError('NIST Sign key/signature size')
            if g['deterministic']:
                if 'rnd' in t:raise ValueError('Unexpected deterministic randomness')
                rnd=bytes(32)
            else:
                rnd=bytes.fromhex(t['rnd'])
                if len(rnd)!=32:raise ValueError('NIST Sign rnd size')
            msg=bytes.fromhex(t['message']) if 'message' in t else b''
            ctx=bytes.fromhex(t['context']) if 'context' in t else b''
            if len(ctx)>255:raise ValueError('NIST context size')
            if reason=='selected' and (64 if g['signatureInterface']=='internal' else 66)+len(ctx)+len(msg)>65535:raise ValueError('Supported NIST message exceeds descriptor')
            reasons[reason]=reasons.get(reason,0)+1
            audit.append(','.join(map(str,[*key,g['parameterSet'],int(g['deterministic']),g['signatureInterface'],g.get('preHash',''),
                g.get('externalMu',''),len(msg),len(ctx),reason])))
            if reason!='selected':continue
            counts[p][int(not g['deterministic'])]+=1
            result.append(dict(i=len(result),op=1,p=p,id=t['tcId'],flavor=-1,fault=0,abort=0,code=0,stage=0,detail=0,
                ctx=ctx,msg=msg,rnd=rnd,ctxlen=len(ctx),mlen=len(msg),xi=bytes(32),sk=sk,body=ctx+msg,
                signature=sig,tg=key[0],tc=key[1],deterministic=g['deterministic'],internal=g['signatureInterface']=='internal'))
    if seen!=set(expected) or counts!=[[30,30] if include_internal else [15,15]]*3:
        raise ValueError('Incomplete NIST Sign selection/audit')
    return result,'\n'.join(audit)+'\n'


def nist_sign_cases(include_internal=False):return nist_sign_corpus(include_internal)[0]


def signature_bytes(p,m):
    q=8380417;gamma=(131072,524288,524288)[p];width=18 if p==0 else 20
    packed=bytearray(m['digest'])
    for poly in m['z']:
        bits=0
        for i,x in enumerate(poly):
            centered=x if x<=q//2 else x-q;v=gamma-centered
            if not 0<=v<(1<<width):raise ValueError('Unencodable signature z')
            bits|=v<<(i*width)
        packed+=bits.to_bytes(256*width//8,'little')
    indices=[];counts=[];omega=(80,55,75)[p]
    for poly in m['hints']:
        if any(x not in (0,1) for x in poly):raise ValueError('Nonbinary signature hint')
        indices.extend(i for i,x in enumerate(poly) if x);counts.append(len(indices))
    if len(indices)>omega:raise ValueError('Signature hint overflow')
    packed+=bytes(indices)+bytes(omega-len(indices))+bytes(counts)
    if len(packed)!=(2420,3309,4627)[p]:raise ValueError('Signature format length')
    return bytes(packed)


@lru_cache(maxsize=180)
def sign_model(original,include_internal=False):
    """Independent arithmetic/counter trace;published signatures remain expected."""
    c=nist_sign_cases(include_internal)[original];p=c['p'];q=8380417;k,l=((4,4),(6,5),(8,7))[p]
    gamma1=(131072,524288,524288)[p];gamma2=(95232,261888,261888)[p];beta=(78,196,120)[p];omega=(80,55,75)[p]
    raw=decode_key_math(c['sk'],p)[0]
    secrets=[[r[3] for r in raw[j:j+256]] for j in range(0,len(raw),256)]
    hats=[ntt_reference.forward(poly) for poly in secrets]
    mu=hashlib.shake_256(c['sk'][64:128]+(b'' if c.get('internal',False) else bytes((0,c['ctxlen'])))+c['body']).digest(64)
    seed=hashlib.shake_256(c['sk'][32:64]+c['rnd']+mu).digest(64)
    matrix=[[reference.sample(0,p,hashlib.shake_128(c['sk'][:32]+bytes((j,row))).digest(4096))[0]
             for j in range(l)] for row in range(k)]
    chain=[]
    for base in range(0,65537-l,l):
        y=[reference.sample(2,p,hashlib.shake_256(seed+(base+j).to_bytes(2,'little')).digest(4096))[0] for j in range(l)]
        yhat=[ntt_reference.forward(poly) for poly in y]
        w=[ntt_reference.inverse([sum(matrix[row][j][i]*yhat[j][i] for j in range(l))%q for i in range(256)]) for row in range(k)]
        pairs=[[mathematical_decompose(value,p) for value in poly] for poly in w]
        high=[[pair[0] for pair in poly] for poly in pairs];low=[[pair[1]%q for pair in poly] for poly in pairs]
        width=6 if p==0 else 4;flat=[v for poly in high for v in poly]
        packed=sum(value<<(width*i) for i,value in enumerate(flat)).to_bytes(len(flat)*width//8,'little')
        digest=hashlib.shake_256(mu+packed).digest((32,48,64)[p])
        challenge=reference.sample(3,p,hashlib.shake_256(digest).digest(4096))[0];chat=ntt_reference.forward(challenge)
        products=[ntt_reference.inverse(ntt_reference.pointwise(chat,hat)) for hat in hats]
        z=[[(a+b)%q for a,b in zip(yj,sj)] for yj,sj in zip(y,products[:l])]
        r0=[[(a-b)%q for a,b in zip(wj,sj)] for wj,sj in zip(low,products[l:l+k])]
        ct0=products[l+k:]
        norms=[tuple(any(min(v,q-v)>=bound for v in poly) for poly in polys)
               for polys,bound in ((z,gamma1-beta),(r0,gamma2-beta),(ct0,gamma2))]
        combined=[[(a+b)%q for a,b in zip(x,t)] for x,t in zip(r0,ct0)]
        hints=[[int(mathematical_decompose((h*2*gamma2+x)%q,p)[0]!=h) for x,h in zip(poly,hi)] for poly,hi in zip(combined,high)]
        weights=tuple(map(sum,hints));violations=tuple(i+1 for i,flags in enumerate(norms) if any(flags))
        if sum(weights)>omega:violations+=(4,)
        chain.append(dict(base=base,digest=digest,norms=norms,weights=weights,violations=violations))
        if not violations:
            if signature_bytes(p,dict(digest=digest,z=z,hints=hints))!=c['signature']:
                raise ValueError(f"Independent compact Sign model differs from NIST tg{c['tg']} tc{c['tc']}")
            return dict(mu=mu,seed=seed,chain=tuple(chain),attempts=len(chain),next_nonce=base+l)
    raise ValueError('Published signing input exhausted all16-bit sampling nonces')


def nist_source_token(operation):
    digest=hashlib.sha256(operation.encode());digest.update((ROOT/'tb/tb_dilithium/tb_main.sv').read_bytes())
    digest.update(Path(__file__).read_bytes());digest.update((HERE/'compare_nist_outputs.py').read_bytes());digest.update(REF.read_bytes());digest.update(NTT_REF.read_bytes())
    for source in sorted((ROOT/'src').rglob('*.sv')):
        digest.update(source.relative_to(ROOT).as_posix().encode());digest.update(source.read_bytes())
    for name in ('tb_process_ranges.sv','cnb_c15_reference.sv',
                 'mhint_c15_reference.sv','tb_process.sv','tb_process_dma.sv','process_c16_reference.sv',
                 'bitunpkg_c16_reference.sv','hint_decode_stage_reference.sv',
                 'tb_process_alu.sv','tb_bitunpkg_ring.sv','process_c17_reference.sv',
                 'verify_c17_reference.sv','tb_process_payload.sv','tb_verify_lifetime.sv',
                 'tb_sampler_writer.sv','tb_sampler_writer_mixed.sv','tb_sampler_writer_queue.sv',
                 'sign_input_c20_reference.sv','sign_c20_reference.sv',
                 'verify_input_c20_reference.sv','verify_c20_reference.sv',
                 'tb_controller_lifetimes.sv','bitunpkg_c21_reference.sv',
                 'tb_unpack_counter.sv','tb_operand_queue.sv',
                 'bitunpkg_c22_reference.sv','tb_decode_fields.sv',
                 'bitpkg_c22_reference.sv','tb_pack_fields.sv','tb_pack_stream.sv',
                 'tb_unpack_pipeline.sv','tb_bank_pipe.sv',
                 'hint_codec_c22_reference.sv','tb_hint_prefix.sv','tb_keccak_registered_launch.sv'):
        path=bench_path(name)
        digest.update(path.relative_to(ROOT).as_posix().encode());digest.update(path.read_bytes())
    for folder in (NIST_KEYGEN,NIST_SIGN,NIST_VERIFY):
        for path in sorted(folder.glob('*.json')):digest.update(path.read_bytes())
    return digest.hexdigest()


def main_artifacts(operation='all'):
    if operation not in ('all','keygen','sign','verify'):raise ValueError('Unknown main operation')
    # Only prepare arithmetic/reference data for the requested operations.
    keys=nist_keygen_cases() if operation in ('all','keygen') else []
    signs=nist_sign_cases(True) if operation in ('all','sign') else []
    verify_rows=[]
    if operation in ('all','verify'):
        for i,c in enumerate(nist_verify_corpus(True)[0]):
            row=dict(c,i=i)
            _,_,h,bad_norm=verify_unpack_math(1,c['p'],c['sig'])
            row['structural_bad']=bad_norm or h is None
            material=None if row['structural_bad'] else verify_equation_material(c['p'],c['pk'],c['sig'],c['ctx'],c['msg'],internal=c.get('internal',False))
            if (False if material is None else material['accept'])!=c['valid']:
                raise ValueError('Independent Verify arithmetic differs from expected verdict')
            row['material']=material;verify_rows.append(row)
    models=[sign_model(i,True) for i in range(len(signs))];rows=[]
    # Preserve prompt order within each operation: all KeyGen, then Sign, then Verify.
    for op,collection in ((0,keys),(1,signs),(2,verify_rows)):
        for i,c in enumerate(collection):
            serial=len(rows)
            rows.append(dict(i=serial,op=op,original=c['i'],p=c['p'],id=0 if serial==0 else 65535 if serial==1 else 16000+serial,
                c=c,model=models[i] if op==1 else None))
    chosen=[]
    for op,collection in ((0,keys),(1,signs),(2,verify_rows)):
        if not collection:continue
        for p in range(3):
            for internal in ((False,) if op==0 else (False,True)):
                candidates=[c for c in rows if c['op']==op and c['p']==p and c['c'].get('internal',False)==internal]
                if not candidates:continue
                if op==1:chosen.append(min(candidates,key=lambda row:(row['model']['attempts'],len(row['c']['body']))))
                else:chosen.append(next(c for c in candidates if op==0 or c['c']['valid']))
    token=nist_source_token(operation)
    def serialize(selected):
        result=[f'{token} {len(selected)}']
        for serial,row in enumerate(selected):
            c=row['c'];op=row['op'];frames=[] if op==0 else [c['sk'],c['body']] if op==1 else [c['pk'],c['sig'],c['ctx']+c['msg']]
            context=0 if op==0 else c['ctxlen'] if op==1 else len(c['ctx']);message=0 if op==0 else c['mlen'] if op==1 else len(c['msg'])
            seed=c['xi'] if op==0 else bytes(32);rnd=c['rnd'] if op==1 else bytes(32)
            siglen=0 if op==0 else len(c['signature']) if op==1 else len(c['sig'])
            lengths=[len(x) for x in frames]+[0]*(3-len(frames));data=[x.hex() or '-' for x in frames]+['-']*(3-len(frames))
            result.append(' '.join(map(str,(serial,op,row['original'],row['p'],row['id'],context,message,siglen,len(frames),*lengths)))+
                f" {int.from_bytes(seed,'little'):064x} {int.from_bytes(rnd,'little'):064x} "+' '.join(data)+f" {('keygen','sign','verify')[op]}_L{(2,3,5)[row['p']]}_tg{c['tg']}_tc{c['tc']} {int(c.get('internal',False))}")
        return '\n'.join(result)+'\n'
    return token,serialize(rows),serialize(chosen),rows,chosen


def main_protocol_artifacts(token, inputs, rows):
    lines=inputs.splitlines()[1:];selected=[]
    def base(op,p):
        candidates=[row for row in rows if row['op']==op and row['p']==p and not row['c'].get('internal',False)]
        if op==1:return min((row for row in candidates if row['c']['body']),key=lambda row:(row['model']['attempts'],len(row['c']['body'])))
        if op==2:return next(row for row in candidates if row['c']['valid'] and row['c']['ctx']+row['c']['msg'])
        return candidates[0]
    def add(c,scenario=0,abort=-1,job=None):
        serial=len(selected);selected.append(dict(c,scenario=scenario,abort=abort,busy=int(scenario==0 and abort<0),id=18000+serial if job is None else job))
    bad=[(1,0,p) for p in range(3)]+[(2,op,op) for op in range(3)]
    bad += [(3,op,p) for op in (1,2) for p in range(3)]+[(4,op,0) for op in (1,2)]+[(5,2,p) for p in range(3)]
    bad += [(scenario,op,p) for scenario,op in ((6,1),(7,1),(8,2),(9,2),(10,2)) for p in range(3)]
    for scenario,op,p in bad:
        job=18000+len(selected);add(base(op,p),scenario=scenario,job=job);add(base((op+1)%3,p),job=job)
    for phase in range(12):
        op=phase//4;p=phase%3;job=19000+phase
        add(base(op,p),abort=phase,job=job);add(base((op+1)%3,p),job=job)
    assert len(selected)==88
    encoded=[f'{token} {len(selected)}']
    for serial,c in enumerate(selected):
        a=lines[c['i']].split();a[0]=str(serial);a[4]=str(c['id'])
        encoded.append(' '.join(a)+f" {c['scenario']} {c['abort']} {c['busy']}")
    return token,'\n'.join(encoded)+'\n',selected



CAPTURE_STEMS = {'full': 'main', 'diagnostic': 'main_diagnostic', 'protocol': 'main_protocol'}


def prepare_capture(suite, operation, out):
    if suite == 'protocol' and operation != 'all':
        raise ValueError('The protocol campaign requires all three operations')
    token, inputs, diagnostic, rows, chosen = main_artifacts(operation)
    if suite == 'protocol':
        _, inputs, rows = main_protocol_artifacts(token, inputs, rows)
    elif suite == 'diagnostic':
        inputs, rows = diagnostic, chosen

    # The capture checker needs the published bytes and independently computed
    # retry/digest information. Keep transport inputs in the separate text file.
    for row in rows:
        case = row['c']
        row['c'] = {field: case[field] for field in ('pk', 'sk', 'signature', 'valid', 'material')
                    if field in case}
        if row['c'].get('material') is not None:
            row['c']['material'] = {'digest': case['material']['digest']}
    def encode(value):
        if isinstance(value, bytes):
            return {'hex_bytes': value.hex()}
        raise TypeError(f'Unexpected expectation type {type(value).__name__}')

    stem = CAPTURE_STEMS[suite]
    input_path = out / f'{stem}_inputs.txt'
    header, _, records = inputs.partition('\n')
    columns = (
        '# First line: source token, number of cases. Each following data row is one command.\n'
        '# Op: 0=KeyGen, 1=Sign, 2=Verify. Level codes: 0=2, 1=3, 2=5.\n'
        '# Seed and randomness are hex bus values (first byte at the right). Frame data is in byte order.\n'
        '# case op original_case level_code job_id context_bytes message_bytes signature_bytes '
        'frame_count frame0_bytes frame1_bytes frame2_bytes seed randomness frame0 frame1 frame2 '
        'case_label internal_message'
    )
    if suite == 'protocol':
        columns += ' scenario abort_phase busy_probe'
    input_path.write_text(f'{header}\n{columns}\n{records}', encoding='ascii')
    manifest = dict(suite=suite, operation=operation, token=token, rows=rows,
                    inputs_sha256=hashlib.sha256(input_path.read_bytes()).hexdigest())
    (out / f'{stem}_expected.json').write_text(json.dumps(manifest, default=encode)+'\n', encoding='ascii')
    print(f'NIST_PREPARE_PASS:{suite}; {len(rows)} commands; token {token}')


def prepare_keygen_uvm(out):
    cases = nist_keygen_cases(require_original_count=False)
    inputs, expected = [], []
    for case in cases:
        index = case['i']
        seed = case['xi'][::-1].hex()
        inputs.append(f"{index} 0 {case['p']} {case['id']} 0 0 0 0 0 {seed} {'0'*64} - - -\n")
        expected.append(f"{index} 0 0 0 0 {case['pk'].hex()} {case['sk'].hex()} - "
                        f"NIST_KeyGen_tg{case['tg']}_tc{case['tc']}\n")
    inputs, expected = ''.join(inputs), ''.join(expected)
    digest = hashlib.sha256(Path(__file__).read_bytes())
    for folder in ('src', 'tb_uvm/tb_uvm_dilithium'):
        for path in sorted((ROOT / folder).rglob('*.sv')):
            digest.update(path.read_bytes())
    digest.update(inputs.encode('ascii'))
    digest.update(expected.encode('ascii'))
    header = f'{digest.hexdigest()} {len(cases)}\n'
    (out / 'uvm_inputs.txt').write_text(
        header
        + '# KG-C01 inputs: published NIST seeds. First line: source token, case count.\n'
        + '# Op 0 is KeyGen. Level codes 0, 1, 2 select levels 2, 3, 5. Read seed bytes from the right.\n'
        + '# case op level_code job_id context_bytes message_bytes signature_bytes stall_profile '
        'reset_after_cycles seed randomness first_frame second_frame message\n'
        + inputs,
        encoding='ascii',
    )
    (out / 'uvm_expected.txt').write_text(
        header
        + '# KG-C01 expected outputs: published NIST keys. First line: source token, case count.\n'
        + '# Match input and expected rows by case. Read the public and secret keys from the left.\n'
        + '# case done_code done_stage done_detail verify_accept public_key secret_key signature NIST_case_id\n'
        + expected,
        encoding='ascii',
    )
    print(f'NIST_PREPARE_PASS:KG-C01; {len(cases)} published KeyGen cases')


# SG-C01 / VF-C01 BEGIN: Keep published case IDs and expectations in the UVM fixtures.
def prepare_sign_verify_uvm(suite, out):
    verify = suite == 'VF-C01'
    op = 2 if verify else 1
    cases = nist_verify_corpus(True)[0] if verify else nist_sign_cases(True)
    inputs, expected = [], []
    labels = set()
    for i, case in enumerate(cases):
        p = case['p']
        ctx, msg = case['ctx'], case['msg']
        level = (2, 3, 5)[p]
        label = f"{'verify' if verify else 'sign'}_L{level}_tg{case['tg']}_tc{case['tc']}"
        if label in labels:
            raise ValueError(f'Duplicate {suite} fixture {label}')
        labels.add(label)
        job = 0 if i == 0 else 65535 if i == 1 else i
        first = case['pk'] if verify else case['sk']
        signature = case['sig'] if verify else case['signature']
        rnd = bytes(32) if verify else case['rnd']
        inputs.append(f"{i} {op} {p} {job} {len(ctx)} {len(msg)} {len(signature)} "
                      f"0 0 {'0'*64} {rnd[::-1].hex()} {first.hex()} "
                      f"{signature.hex() if verify else '-'} {(ctx+msg).hex() or '-'} "
                      f"{int(case['internal'])}\n")
        early = ''
        if verify:
            _, _, hints, bad_norm = verify_unpack_math(1, p, signature)
            if (bad_norm or hints is None) and case['valid']:
                raise ValueError(f'Published valid fixture {label} is structurally invalid')
            early = f' {int(bad_norm or hints is None)}'
        expected.append(f"{i} 0 0 0 {int(verify and case['valid'])} - - "
                        f"{'-' if verify else signature.hex()} {label}{early}\n")
    stimulus, answers = ''.join(inputs), ''.join(expected)
    operation = 'verify' if verify else 'sign'
    digest = hashlib.sha256(nist_source_token(operation).encode('ascii'))
    for source in sorted((ROOT / 'tb_uvm/tb_uvm_dilithium').glob('*.sv')):
        digest.update(source.read_bytes())
    for part in (suite, stimulus, answers):
        digest.update(part.encode('ascii'))
    header = f'{digest.hexdigest()} {len(cases)}\n'
    (out / 'uvm_inputs.txt').write_text(
        header + '# case op level_code job_id context_bytes message_bytes signature_bytes '
        'stall_profile reset_after_cycles seed randomness first_frame second_frame body '
        'internal_message\n' + stimulus, encoding='ascii')
    (out / 'uvm_expected.txt').write_text(
        header + '# case done_code done_stage done_detail accept pk sk signature case_id'
        + (' structural_early_reject' if verify else '') + '\n' + answers, encoding='ascii')
    print(f'NIST_PREPARE_PASS:{suite}; {len(cases)} published cases')
# SG-C01 / VF-C01 END


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--suite', choices=(*CAPTURE_STEMS, 'keygen-uvm', 'SG-C01', 'VF-C01'),
                        default='full')
    parser.add_argument('--operation', choices=('all', 'keygen', 'sign', 'verify'), default='all')
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    if args.suite == 'keygen-uvm':
        prepare_keygen_uvm(args.out)
    elif args.suite in ('SG-C01', 'VF-C01'):
        prepare_sign_verify_uvm(args.suite, args.out)
    else:
        prepare_capture(args.suite, args.operation, args.out)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, AssertionError) as error:
        raise SystemExit(f'NIST PREPARATION FAILED: {error}')
