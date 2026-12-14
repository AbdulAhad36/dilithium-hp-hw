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
start(223)
title('SG-R02     Level 2     ·     signing attempts in order',10)
for i,(name,why) in enumerate([('Hint','Too many'),('Residual','Bound'),('Response','Bound'),('Correction','Bound'),('Signature','Accepted')]):
 x=4+i*87
 label(x+37,32,f'Attempt {i+1}',9)
 unit(x,46,75,34,name,why,sea if i==4 else fade,teal if i==4 else ink,9.1)
 if i!=4:wire((x+75,63),(x+87,63))
title('SG-R03     Level 3     ·     64 rejected attempts before acceptance',103)
for j,reason in enumerate(reasons):
 i=j%16;row=j//16
 if i==0:label(49,126+row*18,f'{j+1} to {j+16}',9.1)
 frame(95+i*20,118+row*18,18,15,fade if reason==1 else sea,line,.5)
 label(104+i*20,125+row*18,'Z' if reason==1 else 'R',8.6,True)
label(216,206,'Z   Response bound (31)         R   Residual bound (33)         Attempt 65 accepted',9.1,True)
save('retryorder')
start(180)
title('Verification outcomes across 90 requests',9)
unit(142,27,148,28,'90 complete requests',fill=fade)
wire((216,55),(216,68),(86,68),(86,88));wire((216,68),(306,68),(306,88))
unit(5,88,162,35,'20 early exits','No digest recorded',fade)
unit(203,88,212,35,'70 digest calculations','Challenge checked against the signature',fade)
wire((86,123),(86,143));wire((308,123),(308,131),(225,131),(225,143));wire((308,131),(365,131),(365,143))
unit(24,143,124,28,'20 rejected',fill=fade)
unit(164,143,122,28,'52 rejected',fill=fade)
unit(302,143,126,28,'18 accepted',fill=sea,c=teal)
save('verifyout')
start(235)
title('Shared functional coverage     ·     28 integrated UVM suites',9)
for j,((hit,total),name) in enumerate(zip(shared,['Operation','Command','Outcome','Transfer waits','Last word','Signing attempts','Successive operations','Memory activity','Reset and recovery'])):
 y=32+20*j
 a.text(4,y,name,va='center',fontsize=9.6)
 for n in range(total):frame(118+n*9,y-5,7.5,10,teal if n<hit else 'white',teal,.65)
 label(399,y,f'{hit} / {total}',9.6,True)
for i,t in enumerate(['Covered bin','Uncovered bin']):
 frame(121+i*110,215,9,10,teal if not i else 'white',teal)
 label(174+i*110,220,t,9.5)
save('sharedbins')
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
