"""Chapter 5 drawings and trace plots. Dimensions in points at six inch print width."""
from metrics5 import *
import os, sys
sys.path.append(str(r.parent/'.tools'))
os.environ['MPLCONFIGDIR']=str(r.parent/'.mpl')
import matplotlib
matplotlib.use('Agg')
import scienceplots
from matplotlib import pyplot as plt
from matplotlib.patches import Rectangle,FancyArrowPatch
from matplotlib.ticker import StrMethodFormatter
plt.style.use(['science','ieee','no-latex'])
plt.rcParams.update({'font.family':'Times New Roman','mathtext.fontset':'stix','text.usetex':False,'svg.fonttype':'none','pdf.fonttype':42,'font.size':10,'axes.linewidth':.65})
k='#102b40'; blue='#235876'; green='#286356';grey='#52616b'
def start(h):
 global f,a
 f=plt.figure(figsize=(6,h/72))
 a=f.add_axes([0,0,1,1],xlim=(0,432),ylim=(h,0))
 a.axis('off')
def save(key):
 for ext in ['png','pdf','svg']:f.savefig(r/'figures'/(key+'.'+ext),dpi=360,facecolor='white',pad_inches=0,bbox_inches=None)
 plt.close(f)
def label(x,y,s,z=10,b=False,c=k):
 return a.text(x,y,s,ha='center',va='center',color=c,fontsize=z,fontweight='bold' if b else 'normal',linespacing=1.09,zorder=5)
# Coordinates are in print points. Arrowheads identify data direction.
from matplotlib.patches import Circle, Polygon, FancyBboxPatch
ink='#18334B'; teal='#146456'; fade='#edf3f7'; sea='#e8f3ef'; grey='#475561'; line='#9BADB7'; rust='#82452B'
def frame(x,y,w,h,fill='white',c=ink,lw=.8,ls='-'):
 a.add_patch(Rectangle((x,y),w,h,lw=lw,ec=c,fc=fill,linestyle=ls,zorder=2))
def unit(x,y,w,h,s,t='',fill='white',c=ink,sz=9.6):
 frame(x,y,w,h,fill,c)
 label(x+w/2,y+h/2-(6.3 if t else 0),s,sz,True,c)
 if t:label(x+w/2,y+h/2+6.3,t,8.7,False,c)
def wire(*p,c=ink,lw=1,dash=False,arrow=True,both=False):
 x,y=zip(*p)
 a.plot(x,y,c=c,lw=lw,ls='--' if dash else '-',zorder=3)
 if arrow:
  for u,v in [(p[-2],p[-1])]+([(p[1],p[0])] if both else []):
   a.add_patch(FancyArrowPatch(u,v,arrowstyle='-|>',lw=.7,color=c,mutation_scale=8,shrinkA=0,shrinkB=0,zorder=4))
def dot(x,y,c=ink):a.add_patch(Circle((x,y),2,fc=c,ec='none',zorder=5))
def node(x,y,t,rad=10):
 a.add_patch(Circle((x,y),rad,fc='white',ec=ink,lw=1,zorder=4));label(x,y,t,11,True)
def mux(x,y,w,h):
 a.add_patch(Polygon([(x,y),(x+w,y+7),(x+w,y+h-7),(x,y+h)],closed=True,fc=fade,ec=ink,lw=.9,zorder=3))
def title(t,y):
 a.text(4,y,t,fontsize=10.3,fontweight='bold',va='center',color=ink)
def bar(x,y,w,n,c=teal):
 for j in range(n):frame(x+j*w/n,y,w/n,9,sea,c,.5)

start(327)
unit(6,5,192,32,'NIST cases or C reference','Prepare files before simulation',fade)
unit(240,5,185,32,'dilithium_regression_test','Select suites and start sequences',fade)
unit(6,55,155,32,'Input queue and sequence','One item per command',fade)
wire((78,37),(78,55))
wire((338,37),(338,46),(174,46),(174,70),(161,70),c=grey,dash=True)
frame(4,99,424,116,'white',line,.9,'--')
label(334,111,'dilithium_env',10,True)
frame(14,121,225,81,'white',teal,.9,'--')
label(142,132,'Active agent',9.6,True,teal)
unit(20,152,68,28,'Sequencer',fill=sea,c=teal,sz=9.1)
unit(101,152,57,28,'Driver',fill=sea,c=teal)
unit(171,152,61,28,'Monitor',fill=sea,c=teal)
wire((54,87),(54,152));wire((88,166),(101,166))
unit(48,233,234,30,'dilithium_if','Command, data and observation probes',fade)
unit(90,286,150,31,'DUT    dilithium','Shared hardware',fade)
wire((129,180),(129,233));wire((201,233),(201,180))
wire((165,263),(165,286),both=True)
unit(258,131,159,32,'Scoreboard','Compare and retire')
unit(258,178,159,31,'Coverage collector','Sample checked results',sea,teal)
wire((232,166),(248,166),(248,147),(258,147))
wire((338,163),(338,178),c=teal)
wire((184,37),(184,87),(410,87),(410,131),c=rust,dash=True)
label(307,78,'Expected file',9.4,True,rust)
label(357,245,'Solid lines',9.5,True)
label(357,258,'Data and observations',9)
label(357,283,'Dashed arrows',9.5,True)
label(357,296,'Control or reference',9)
label(75,275,'tb_top',9.3,True)
save('uvmflow')
start(228)
title('A    Preparing the reference',10)
for i,(h,t) in enumerate([('Published cases','Group and case IDs'),('Custom requests','C model or calculation')]):
 unit(6,27+51*i,127,34,h,t,fade)
unit(168,52,107,37,'Match records','Case order and count',sea,teal)
for y in [44,95]:wire((133,y),(150,y),(150,70),(168,70))
for y,h in [(26,'Inputs'),(77,'Expected results')]:
 unit(302,y,124,35,h,'One file per suite',fade)
 wire((275,70),(286,70),(286,y+17),(302,y+17))
title('B    Comparing one public key word in KG-C01',139)
label(56,163,'Byte index',9.5,True);label(56,186,'Reference',9.5,True);label(56,209,'RTL output',9.5,True)
for j,digit in enumerate(bytes.fromhex('0b89806f0eec39f2')):
 x=111+j*39
 label(x+19,163,str(j),9.5)
 for y in [175,198]:
  frame(x,y,38,22,sea if y==198 else fade,line)
  label(x+19,y+11,f'{digit:02X}',10,True)
save('refbytes')
start(181)
title('Level 2 key generation     ·     group 1, case 1',10)
for i,(sig,idx) in enumerate([('Core 0 busy',1),('Core 1 busy',0),('Sampler active',2),('Key transfer',5)]):
 y=50+i*29
 label(49,y+6,sig,9.7,True)
 for j in range(14):
  x=104+23*j;cycle=49+j
  if i==0:
   label(x+11,31,str(cycle),8.4)
   wire((x,40),(x,156),arrow=False,c='#bbcbd4',lw=.45)
  bits=traces[0][cycle-1];val=bits[idx];last=traces[0][cycle-2][idx]
  wire((x,y+13*(1-last)),(x,y+13*(1-val)),(x+23,y+13*(1-val)),c=teal if i==3 else ink,lw=1.35,arrow=False)
label(263,172,'Clock after command acceptance',9.5)
save('measured')
start(163)
title('SG-R02     Decisions reported by the signing controller',10)
obs=[int(row.split()[-1]) for row in read(z/'SG-R02/uvm_outputs.txt').splitlines() if row.startswith('R ')]
assert obs==[4,2,1,3]
why={4:('Hint weight','Too many hints'),2:('Low part','Over bound'),1:('Response','Over bound'),3:('Correction','Over bound')}
for i,reason in enumerate(obs):
 x=4+i*87
 unit(x,32,75,36,*why[reason],fade,ink,9.1)
 wire((x+75,50),(x+87,50))
unit(352,32,75,36,'Accepted','Release result',sea,teal,9.1)
wire((5,75),(5,81),(340,81),(340,75),arrow=False)
wire((172,81),(172,107))
wire((390,68),(390,93),(354,93),(354,107),c=teal)
unit(5,107,268,42,'During retries','Check rejection order and confirm output stays idle',fade,ink)
unit(284,107,143,42,'During output','Compare signature bytes',sea,teal)
save('retryorder')
start(178)
title('Verification decisions in the full RTL simulation',9)
unit(128,27,176,28,'Verification request',fill=fade)
wire((216,55),(216,67),(86,67),(86,85));wire((216,67),(306,67),(306,85))
unit(5,85,162,35,'Early decision','No final digest in the capture',fade)
unit(190,85,234,35,'Final digest recorded','Compare the digest with the software result',fade)
wire((86,120),(86,142));wire((308,120),(308,130),(234,130),(234,142));wire((308,130),(364,130),(364,142))
unit(24,142,124,28,'Rejected',fill=fade)
unit(174,142,120,28,'Rejected',fill=fade)
unit(304,142,120,28,'Accepted',fill=sea,c=teal)
save('verifyout')
start(211)
title('KG-C02     Seed pattern and security level',9)
keys=['zeros','ones','aa55','alternating_55aa','ascending','descending','uneven']
names=['All zeros','All ones','Alternating AA then 55','Alternating 55 then AA','Ascending bytes','Descending bytes','Irregular bytes']
cross=set(re.findall(r'(?m)^\s*bin <(\w+),level([235])>\s+\d+\s+\d+\s+-\s+Covered',report))
for j,level in enumerate('235'): label(232+73*j,36,'Level '+level,10,True)
label(76,36,'Input seed',10,True)
for i,(key,name) in enumerate(zip(keys,names)):
 y=56+i*19
 a.text(9,y,name,fontsize=9.8,ha='left',va='center',color=k)
 wire((5,y-10),(422,y-10),c='#c2cdd2',lw=.5,arrow=False)
 for j,level in enumerate('235'):
  assert (key,level) in cross
  x=232+73*j
  a.add_patch(Circle((x,y),5.4,ec=teal,fc=sea,lw=.8,zorder=2))
  wire((x-3,y),(x-1,y+2.4),(x+3,y-2.5),c=teal,lw=1.2,arrow=False)
wire((5,180),(422,180),arrow=False,c=line,lw=.6)
label(215,196,'A tick marks a checked key pair for that seed pattern and level.',9.7)
save('seedcross')
start(160)
title('Functional check on the DE1-SoC',10)
for i,(h,t) in enumerate([('Host computer','Prepare request'),('USB Blaster II','JTAG byte stream'),('FPGA controller','Load input memory')]):
 unit(5+151*i,31,119,35,h,t,fade)
 if i<2:wire((124+151*i,49),(156+151*i,49))
unit(307,100,119,37,'ML-DSA core','Execute one request',sea,teal)
wire((366,66),(366,100))
unit(156,100,119,37,'Board reply','Status and result',fade)
wire((307,118),(275,118))
unit(5,100,119,37,'Host comparison','Check bytes or verdict',sea,teal)
wire((156,118),(124,118))
wire((64,66),(64,100),c=rust,dash=True)
label(121,83,'Expected result',9,True,rust)
label(216,151,'The board reply returns over the same JTAG link.',9)
save('boardcheck')
