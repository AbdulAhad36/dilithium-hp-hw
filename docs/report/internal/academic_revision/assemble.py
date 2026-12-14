"""Build the assembled thesis from the approved v4 shell and the five Word review files."""
from pathlib import Path
from evidence_figures import place_evidence
from docx import Document
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
from docx.shared import Pt
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.text import WD_ALIGN_PARAGRAPH as Align
from docx.text.paragraph import Paragraph
from copy import deepcopy as clone
from hashlib import sha256
from io import BytesIO
from collections import Counter
import re
r=Path(__file__).resolve().parent
root=r.parents[1]
out=root/'output'/'Academic_revision'
original=root/'internal/template/reference_readonly.docx'
assert sha256(original.read_bytes()).hexdigest()=='3b9b1b67ad382f2ae3e75c74321daa5f7ddcbd696c98247c017cad4b4228a693'
d=Document(root/'Dilithium_MidYear_Report_v4_keccak_comparison.docx')
files=sorted(out.glob('Chapter_0[1-5]*.docx'))
assert len(files)==5
p=d.paragraphs
assert p[73].text.startswith('Appendix A') and p[72]._p.xpath('w:pPr/w:sectPr')
body=d._element.body
def remove(e):
 e.getparent().remove(e)
def replace(para,text):
 runs=para.runs
 if not runs:para.add_run(text)
 else:
  for run in runs[1:]:remove(run._r)
  runs[0].text=text
 return para
def setp(i,text):return replace(p[i],text)
def append(base,text,anchor=None):
 el=clone(p[base]._p)
 if anchor is None:body.sectPr.addprevious(el)
 else:anchor._p.addprevious(el)
 return replace(Paragraph(el,d),text)
def clean_breaks(el):
 for b in el.xpath('.//w:br[@w:type="page"]|.//w:lastRenderedPageBreak'):remove(b)
def element(tag,**kw):
 x=OxmlElement('w:'+tag)
 for k,v in kw.items():x.set(qn('w:'+k),str(v))
 return x
for i in range(73,len(p)):remove(p[i]._p)
for i in range(73):clean_breaks(p[i]._p)
for i in [13,14,15,29,32,35]:remove(p[i]._p)
for i in (17,26,28,30,33,36,37,38,59,68,70):p[i].paragraph_format.page_break_before=True
for bm in body.xpath('.//w:bookmarkStart|.//w:bookmarkEnd'):remove(bm)
setp(6,'Master of Engineering in Electronics\nSpecialisation in Integrated Circuit Design')
for i in (9,24):setp(i,'EL-25B5008')
setp(11,'Dr. Fahim Ul Haq')
setp(12,'NED University of Engineering & Technology')
setp(16,'© NED University of Engineering & Technology. All Rights Reserved, December 2026')
setp(18,'I declare that I am the sole author of this thesis. I also grant NED University of Engineering and Technology permission to reproduce and distribute electronic or paper copies of this thesis.')
setp(27,'I am grateful to my supervisor, Dr. Fahim Ul Haq, for his guidance and support throughout this research. I thank the Department of Electronics at NED University of Engineering and Technology for providing the design tools and computing facilities used for simulation and synthesis. I also thank my family and friends for their encouragement throughout this work.')
# Keep the author’s declaration as an unsigned form. The certificate awaits the supervisor.
setp(58,'The accelerator supports Goal 9 through the development and testing of digital signature hardware for computing infrastructure. It relates to Goal 16 through the use of digital signatures to check the origin and integrity of electronic records. A recipient can verify a signed record with the public key and detect a change to its contents.')
setp(60,'This thesis is submitted in partial fulfilment of the requirements for the degree of Master of Engineering in Electronics with specialisation in Integrated Circuit Design.')
setp(62,'Student: Muhammad Abdul Ahad                         Seat Number: EL-25B5008')
setp(63,'Similarity report reviewed on\t____________________\nOverall similarity index\t____________________\nHighest similarity from a single source\t____________________')
for i in (61,62,63):
 p[i].alignment=Align.LEFT
 p[i].paragraph_format.first_line_indent=Pt(0)
 p[i].paragraph_format.space_before=Pt(10)
p[63].paragraph_format.tab_stops.add_tab_stop(Pt(245))
p[63].paragraph_format.line_spacing=2
p[16].paragraph_format.space_before=Pt(44)
for i in (3,4,7,10):p[i].paragraph_format.space_before=Pt(21)
setp(65,'_________________________________')
setp(66,'Signature of supervisor and date')
setp(67,'Dr. Fahim Ul Haq')
for i in (65,66,67):p[i].alignment=Align.CENTER
setp(69,'The official similarity report for the complete thesis is to be attached here.')
abstract=[
'The Module-Lattice-Based Digital Signature Algorithm (ML-DSA) uses polynomial arithmetic, hashing and sampling to generate keys, sign messages and verify signatures. These operations share many computations, but they use intermediate results in different orders. The scheduling of memory accesses therefore affects how much of the available arithmetic capacity can be used.',
'This thesis presents a hardware accelerator for ML-DSA-44, ML-DSA-65 and ML-DSA-87. A shared transform engine works alongside two Keccak cores, a sampler and coefficient processing circuits. The controllers schedule access to four dual port memory banks. They release matrix storage after its last use and overlap the processing of one row with arithmetic on the next. During signing, the controller also manages repeated attempts and releases a signature only after the candidate satisfies the required bounds.',
'The Artix-7 implementation met a clock period of 5.880 ns and used 44,985 lookup tables, 22,971 flip flops, 18.5 block RAM tiles and eight DSP blocks. At this period the simulated cycle counts give mean key generation times from 27.89 to 68.52 µs across the parameter sets. Mean signing times ranged from 230.22 to 417.24 µs, including retries. Verification averaged 33.65 to 68.61 µs for the mixture of valid and invalid signatures tested.',
'The verification environment used the Universal Verification Methodology to check intermediate values, interface timing and recovery after interrupted requests. A separate simulation compared complete outputs with published NIST test vectors. A physical implementation on a Cyclone V DE1-SoC board operating at a nominal 85 MHz reproduced the expected key pairs, signatures and verification decisions for the applied vectors.'
]
setp(71,abstract[0])
for s in abstract[1:-1]:append(71,s,p[72])
setp(72,abstract[-1])
for par in [p[71],p[72]]:par.paragraph_format.first_line_indent=Pt(0)
# TOC inside the original content control. Omit its own heading.
tocstyle=d.styles.add_style('Contents Title',WD_STYLE_TYPE.PARAGRAPH)
tocstyle.base_style=d.styles['FM Head']
p[28].style=tocstyle
for sty in ('toc 1','toc 2','toc 3','table of figures'):
 pf=d.styles[sty].paragraph_format
 pf.right_indent=Pt(20)
 for t in d.styles[sty].element.xpath('.//w:tab[@w:val="right"]'):t.set(qn('w:pos'),'9026')
 if sty=='table of figures':
  d.styles[sty].font.size=Pt(11)
  pf.line_spacing=Pt(13.0)
  pf.keep_together=True
 else:
  pf.space_after=Pt(1.5)
  if sty=='toc 1':
   d.styles[sty].font.bold=True
   pf.space_before=Pt(2)
   pf.keep_with_next=True
ctl=body.xpath('w:sdt/w:sdtContent')[0]
for child in list(ctl):ctl.remove(child)
el=element('p')
ctl.append(el)
toc=Paragraph(el,d);toc.style='toc 1'
toc.add_run()._r.append(element('fldChar',fldCharType='begin'))
instr=element('instrText')
instr.set(qn('xml:space'),'preserve')
instr.text=' TOC \\o "1-3" \\h \\t "FM Head,1,FM Sub,2" '
toc.add_run()._r.append(instr)
toc.add_run()._r.append(element('fldChar',fldCharType='separate'))
toc.add_run('Contents')
toc.add_run()._r.append(element('fldChar',fldCharType='end'))

abbreviations="""ACVP|Automated Cryptographic Validation Protocol
AES|Advanced Encryption Standard
ALM|Adaptive logic module
AVX2|Advanced Vector Extensions 2
BRAM|Block random access memory
CT|Cooley–Tukey butterfly
DSP|Digital signal processing
DUT|Device under test
ECDSA|Elliptic Curve Digital Signature Algorithm
ENS|Equivalent number of slices
FF|Flip flop
FIPS|Federal Information Processing Standards
FN-DSA|FFT over NTRU lattice based digital signature algorithm
FPGA|Field programmable gate array
GS|Gentleman–Sande butterfly
INTT|Inverse number theoretic transform
JSON|JavaScript Object Notation
JTAG|Joint Test Action Group
LUT|Lookup table
M10K|Intel embedded memory block with 10,240 bits
ML-DSA|Module lattice based digital signature algorithm
ML-KEM|Module lattice based key encapsulation mechanism
MLWE|Module learning with errors
MSIS|Module short integer solution
NIST|National Institute of Standards and Technology
NTT|Number theoretic transform
PLL|Phase locked loop
RAM|Random access memory
RSA|Rivest–Shamir–Adleman
RTL|Register transfer level
SHA|Secure Hash Algorithm
SHAKE|Secure Hash Algorithm KECCAK
SLH-DSA|Stateless hash based digital signature algorithm
USB|Universal Serial Bus
UVM|Universal Verification Methodology
XOF|Extendable output function
XOR|Exclusive OR"""
symbols="""n|Number of coefficients in a polynomial, 256
q|Coefficient modulus, 8,380,417
R_{q}|Polynomial ring over integers modulo q with X^{256} = −1
ζ|Primitive 512th root of unity modulo q used in the transform
T, T^{−1}|Forward and inverse number theoretic transforms
⊙|Componentwise multiplication
k, ℓ|Number of rows and columns of the public matrix
A|Public matrix of polynomials
ξ|Input seed for key generation
ρ, ρ′|Seeds for generating the public matrix and the secret vectors
K|Secret seed used in signing
s₁, s₂|Short secret polynomial vectors
η|Bound on the magnitude of a secret coefficient
t|Public vector before rounding, As₁ + s₂
t₁, t₀|High and low parts of t
d|Number of low bits separated by power of two rounding
pk, sk|Encoded public key and secret key
tr|Hash of the encoded public key
M, M′|Message and formatted message
ctx, rnd|Context string and signing randomness
μ|Message representative
ρ″, κ|Seed and counter used to generate signing masks
y, w|Masking vector and its matrix product Ay
w₁|High part of the commitment w
D, D′|Challenge digest and its reconstruction during verification
c, τ|Challenge polynomial and its number of nonzero coefficients
z|Response vector in a signature
γ₁, γ₂|Parameters for mask sampling and coefficient decomposition
β|Bound used in the rejection tests, τη
h, ω|Hint vector and its maximum permitted weight
λ|Target collision strength of the challenge digest in bits
‖·‖_{∞}|Largest absolute value of the centred coefficients
∥|Concatenation of byte strings
r, b|Sponge rate and permutation width
C_{sign}|Number of clock cycles per signing operation"""
def glossary(t,items):
 row=clone(t.rows[1]._tr)
 for old in t.rows[1:]:remove(old._tr)
 for s in items.splitlines():
  t._tbl.append(clone(row))
  for c,txt in zip(t.rows[-1].cells,s.split('|')):
   par=c.paragraphs[0];replace(par,'')
   for part in re.split(r'([_^]\{[^}]+\})',txt):
    if not part:continue
    script=part[0] in '^_'
    run=par.add_run(part[2:-1] if script else part)
    run.font.name='Times New Roman';run.font.size=Pt(10.5)
    if script:
     if part[0]=='^':run.font.superscript=True
     else:run.font.subscript=True
   par.paragraph_format.space_before=Pt(0);par.paragraph_format.space_after=Pt(0)
   par.paragraph_format.line_spacing=1.
   par.alignment=Align.LEFT
  t.rows[-1]._tr.get_or_add_trPr().append(element('cantSplit'))
 for cell in t.rows[0].cells:
  for x in cell._tc.xpath('.//w:shd'):remove(x)
  for run in cell.paragraphs[0].runs:
   run.font.color.rgb=None
   run.bold=True
   run.font.size=Pt(11)
glossary(d.tables[0],abbreviations);glossary(d.tables[1],symbols)
# Chapter files use local relationship IDs and in some cases identical bookmark names.
# Assign all objects document-wide identities. Preserve native fields, tables and equations.
book,draw=0,2
refs={}
def import_node(node,src,ch):
 global book,draw
 node=clone(node)
 for e in node.iter():
  for k in (qn('r:id'),qn('r:embed'),qn('r:link')):
   val=e.get(k)
   if not val:continue
   rel=src.part.rels[val]
   if rel.is_external:
    dest=d.part.relate_to(rel.target_ref,rel.reltype,is_external=True)
   elif rel.reltype.endswith('/image'):
    dest=d.part.get_or_add_image(BytesIO(rel.target_part.blob))[0]
   else:
    assert d.part.rels[val].target_ref==rel.target_ref
    dest=val
   e.set(k,dest)
 for start in node.xpath('.//w:bookmarkStart'):
  book+=1
  key=start.get(qn('w:id'));name=start.get(qn('w:name'))
  start.set(qn('w:id'),str(book));start.set(qn('w:name'),f'b{ch}_'+name[4:])
  for end in node.xpath(f'.//w:bookmarkEnd[@w:id="{key}"]'):end.set(qn('w:id'),str(book))
 for fld in node.xpath('.//w:fldSimple'):
  value=fld.get(qn('w:instr')).replace('REF ch1_',f'REF b{ch}_')
  fld.set(qn('w:instr'),value)
 for a in node.xpath('.//wp:docPr'):
  draw+=1;a.set('id',str(draw));a.set('name',f'Chapter {ch} drawing {draw-2}')
 body.sectPr.addprevious(node)
 return node
for ch,f in enumerate(files,1):
 src=Document(f);bib=False
 for node in src._element.body:
  if node.tag==qn('w:sectPr'):continue
  text=''.join(node.xpath('.//w:t/text()'))
  if text.strip()=='References':
   bib=True;refhead=clone(node);continue
  if bib:
   if not text.strip():continue
   m=re.match(r'\[(\d+)\]',text);assert m,text
   n=int(m[1])
   if n not in refs or len(text)>len(refs[n][0]):refs[n]=(text,node,src,ch)
   continue
  node=import_node(node,src,ch)
  if text==f'Chapter {ch}':
   para=Paragraph(node,d)
   para.paragraph_format.keep_with_next=True
   if ch>1:para.paragraph_format.page_break_before=True
 assert bib
# The first body section ends at the landscape comparison. Continue Arabic numbers thereafter.
assert len(d.sections)==4
for x in list(body.sectPr):
 if x.tag in [qn('w:'+s) for s in ('headerReference','footerReference','pgNumType','type')]:remove(x)
assert [e.get(qn('w:start')) for e in body.xpath('.//w:pgNumType')]==['1','1']

def appendix(proto,text):
 para=append(proto,text)
 clean_breaks(para._p)
 if proto in [73,75]:para.paragraph_format.keep_with_next=True
 if proto==77:
  para.paragraph_format.keep_together=True
  para.paragraph_format.line_spacing=1.15
  for s in para._p.xpath('.//w:shd'):remove(s)
 return para
appendix(73,'Appendix A   Reproduction and Tooling').paragraph_format.page_break_before=True
appendix(75,'A.1  Simulation and verification')
appendix(74,'The simulation scripts use the repository source tree, the NIST vector files and the local C reference. Run the following commands in PowerShell from the repository root with Python, a C compiler and Questa on the search path. Preserve the results of an earlier run before reusing its output directory.')
appendix(77,'Set-Location sim/dilithium\nvsim -do "set DILITHIUM_RUN nist; do run_uvm.do"')
appendix(74,'The full run captures the transferred words and calls the comparison script after the simulation. The final comparison checks the reconstructed outputs against the expected answers. For a focused UVM run, select the test by its plan identifier. The following example checks the published key generation cases.')
appendix(77,'vsim -do "set DILITHIUM_RUN verification; set DILITHIUM_UVM_SUITE KG-C01; do run_uvm.do"')
appendix(74,'The UVM results directory for the selected test contains its input and expected records. The checked case file associates a completed request with its result. The timing file records the delays observed at the interface. Keep the coverage database with these files when comparing runs.')
appendix(75,'A.2  Implementation and board experiment')
appendix(74,'The Artix-7 project is in FPGA/Vivado/dilithium. For timing comparisons use the final physical optimisation checkpoint described in Section 4.4.2. The design clock, implementation settings and stage at which the report was generated determine which figures can be compared.')
appendix(74,'The Cyclone V board project is dilithium_jtag.qpf in FPGA/Quartus/cyclone_v. Configure the DE1-SoC using the matching programming file and the onboard USB Blaster II. From the repository root, start the receiver in one terminal. Issue the second command in another terminal after the receiver is ready.')
appendix(77,'python FPGA/Quartus/cyclone_v/benchmark.py --listen\npython FPGA/Quartus/cyclone_v/benchmark.py --send --suite all')
appendix(74,'The host checks the returned keys, signatures and decisions. Use the clock count returned by the FPGA for the computation interval. The elapsed time measured at the computer also includes communication with the board.')
body.sectPr.addprevious(refhead)
assert sorted(refs)==list(range(1,42))
for n,(_,node,src,ch) in sorted(refs.items()):import_node(node,src,ch)
place_evidence(d,root/'screenshots')
bms=body.xpath('.//w:bookmarkStart/@w:name')
assert len(bms)==len(set(bms))==86
for inst in body.xpath('.//w:fldSimple/@w:instr'):
 if inst.startswith('REF '):assert inst.split()[1] in bms,inst
assert len(d.tables)==48 and len(d.inline_shapes)==47
d.core_properties.title=p[4].text+' '+p[5].text
d.core_properties.author='Muhammad Abdul Ahad'
d.core_properties.subject='Master of Engineering in Electronics, Integrated Circuit Design'
d.core_properties.comments=''
d.core_properties.keywords='ML-DSA, Dilithium, FPGA, hardware acceleration, functional verification'
d.core_properties.last_modified_by='Muhammad Abdul Ahad'
d.save(r/'assembled.docx')
print('Assembled',len(d.paragraphs),len(d.inline_shapes),len(d.tables),len(refs))
