"""Chapter 4 drawings and trace plots. Dimensions in points at six inch print width."""
from metrics4 import *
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
start(350)
title('Command and ownership',9)
unit(4,25,93,38,'Command','Operation and level')
unit(123,25,153,38,'Main controller','Accept, select and retire',fade)
unit(307,25,121,38,'Completion','Identifier and status')
wire((97,44),(123,44));wire((276,44),(307,44))
for i,txt in enumerate(['Key generation','Signing','Verification']):
 x=4+i*144
 unit(x,86,136,25,txt)
 wire((x+68,75),(x+68,86),c=teal,dash=True)
 wire((x+68,111),(x+68,127),c=teal,dash=True,both=True)
wire((72,75),(360,75),arrow=False,c=teal,dash=True);wire((216,63),(216,75),arrow=False,c=teal,dash=True)
unit(4,127,424,22,'Selected requests, grants and completion responses',fill=sea,c=teal)
for x in (57,167,274,378):wire((x,149),(x,180),c=teal,dash=True,both=True)
label(112,165,'Datapath',9.4,True)
unit(4,180,93,36,'Dual Keccak','Two states',fade)
unit(127,180,81,36,'Sampler','Two contexts',fade)
unit(224,180,98,36,'NTT','Four butterflies',fade)
unit(337,180,91,36,'Process','Four lanes',fade)
wire((97,198),(127,198));label(112,189,'64 bits',8.5)
unit(4,233,93,29,'Input decoder')
unit(127,233,81,29,'Writer')
wire((97,247),(127,247));wire((167,216),(167,233))
wire((167,262),(167,278),lw=1.5);wire((273,216),(273,278),lw=1.5,both=True);wire((382,216),(382,278),lw=1.5,both=True)
label(298,247,'92 bits',8.6);label(357,247,'92 bits',8.6)
unit(4,278,424,22,'Memory router     •     port allocation and conflict checks',fill=sea,c=teal)
for j in range(4):
 x=4+j*108
 unit(x,318,100,26,'Bank '+str(j)+'   A  /  B')
 for dx in [34,66]:wire((x+dx,300),(x+dx,318),both=True)
save('system')
start(272)
title('Independent state updates',10)
unit(6,26,87,35,'Input stream','64 bit words')
unit(121,26,181,35,'Dispatcher','Core number and job identifier',sea,teal)
wire((93,43),(121,43))
label(365,34,'Launch spacing',9,True);label(365,48,'at least 26 clocks',9)
for i,x in enumerate([6,225]):
 frame(x,82,201,89,'white',line)
 label(x+98,94,'Core '+str(i),10,True)
 for b in range(5):
  for d in range(5):frame(x+11+9*b,105+9*d,9,9,sea if b==d else fade,blue,.55)
 label(x+34,163,'25 lanes',8.4)
 unit(x+87,109,95,34,'Round logic','24 updates',fade)
 wire((x+56,117),(x+87,117));wire((x+135,143),(x+135,157),(x+70,157),(x+70,140),(x+56,140),c=teal)
 wire((160+i*101,61),(160+i*101,71),(x+33,71),(x+33,105))
 wire((x+34,150),(x+34,152),(x+64,152),(x+64,189),(176+i*80,189),(176+i*80,198))
unit(134,198,164,26,'One tagged word per transfer',fill=sea,c=teal)
wire((160,224),(160,232),(93,232),(93,241));wire((270,224),(270,232),(335,232),(335,241))
unit(6,241,176,26,'Sampler bridge   2 × 64 bits')
unit(248,241,178,26,'Digest return   up to 128 bits')
save('keccakpath')
start(288)
title('Matrix extraction from three successive SHAKE words',9)
for i in range(3):
 label(30,41+i*28,'Word '+str(i),9,True)
 for j in range(8):
  b=i*8+j; z=b//3
  frame(60+45*j,29+i*28,45,24,[fade,sea,'#faf0e7'][z%3],grey,.6)
  label(82.5+45*j,41+i*28,f'{chr(65+z)}{b%3}',9.8,True,[ink,teal,rust][z%3])
for j in range(8):
 label(82.5+j*45,21,'Byte '+str(j),8.5)
label(216,122,'A0, A1 and A2 form candidate A. Candidate C spans words 0 and 1.',9)
unit(5,139,115,33,'23 bit candidate','Drop the top bit')
unit(150,139,132,33,'Range test','Keep values below q',fade)
unit(312,139,114,33,'Compaction','Retain input order')
wire((120,155),(150,155));wire((282,155),(312,155))
wire((369,172),(369,188),(26,188),(26,238),arrow=False,c=teal)
for i in [0,1]:
 y=208+30*i
 wire((26,y),(99,y),c=teal);label(63,y-7,'Core '+str(i),8.5)
 bar(99,y-5,199,32)
 wire((298,y),(325,y))
unit(325,198,101,52,'Writer','4 × 23 bits',sea,teal)
label(196,262,'32 coefficient positions per context',9)
label(216,279,'Matrix path shown. Colour identifies the candidate to which each byte belongs.',8.6,False,grey)
save('sampling')
start(304)
title('First stage of a forward transform',10)
for i,txt in enumerate(['Word 0','Word 32']):
 y=29+i*24
 label(41,y+10,txt,9.3,True)
 for j in range(4):unit(87+j*64,y,64,20,str(j+i*128),fill=sea if i else fade)
label(383,50,'Coefficient\nindices',9)
for j in range(4):
 x=119+j*64
 wire((x,73),(x,103))
 unit(x-26,103,52,28,'BF '+str(j),fill=fade)
 wire((x,131),(x,150))
label(41,116,'Twiddle\nROM',9.3,True)
wire((68,116),(76,116),(76,95),(321,95),c=teal,dash=True,arrow=False)
for j in range(4):wire((129+j*64,95),(129+j*64,103),c=teal,dash=True)
unit(87,150,256,23,'Order results for the next pair distance')
wire((343,161),(420,161),(420,262),(353,262),c=teal)
label(380,149,'Stage 8',8.7)
for j,w in enumerate([32,32,16]):
 x=87+89*j
 wire((x+37,173),(x+37,198))
 unit(x,198,78,34,'FIFO '+str(j),str(w)+' words',sea,teal)
 wire((x+37,232),(x+37,246),arrow=False)
wire((302,246),(10,246),(10,85),(93,85),arrow=False)
for j in range(4):
 x=119+j*64
 wire((x-26,85),(x-13,85),(x-13,103),c=ink)
 if j!=3:wire((x-13,85),(x+38,85),arrow=False)
label(48,188,'Later\nstages',9,True)
unit(209,252,144,22,'Final bank writes',fill=sea,c=teal)
label(216,290,'Each butterfly (BF) accepts one pair. Four pairs enter together.',9)
save('nttpath')
start(223)
title('Arithmetic in one forward butterfly',10)
for x,y,v in [(14,54,'b'),(75,26,'ζ'),(14,109,'a')]:label(x,y,v,11,True)
node(75,54,'×');wire((25,54),(65,54));wire((75,33),(75,44))
node(166,54,'+');wire((85,54),(156,54));wire((25,109),(166,109),(166,64));dot(117,109)
unit(198,37,99,34,'Reduce mod q','Register u',fade)
wire((176,54),(198,54));wire((297,54),(400,54));label(414,54,'u',11,True)
wire((117,109),(117,153),(147,153));unit(147,135,95,36,'Double a','Align with u',sea,teal)
wire((242,153),(308,153));node(318,153,'−')
wire((318,54),(318,143));dot(318,54)
wire((328,153),(345,153));unit(345,135,64,36,'Correct','mod q',fade)
wire((409,153),(423,153));label(422,139,'v',10.4,True)
label(216,195,'The same product supplies both results. The delayed path carries 2a.',9.4)
label(216,212,'Functional connections are shown without individual pipeline registers.',8.6,False,grey)
save('bfcalc')
start(231)
title('One group entering Process',9)
for j in range(4):
 x=4+j*70
 unit(x,27,65,22,'Lane '+str(j),fill=fade)
 wire((x+32,49),(x+32,66))
unit(4,66,275,30,'Add the matching four coefficients of s₂',fill=sea,c=teal)
unit(304,27,123,22,'Second secret',fill=fade)
wire((366,49),(366,81),(279,81))
wire((142,96),(142,116))
unit(4,116,275,27,'Power2Round     t = 8192 × t₁ + t₀')
wire((72,143),(72,175));wire((210,143),(210,175))
label(43,158,'Low',9);label(182,158,'High',9)
unit(4,175,128,36,'Store t₀','Four residues per word',fade)
unit(152,175,121,36,'Pack t₁','4 × 10 bits per group',fade)
wire((273,193),(302,193))
unit(302,175,125,36,'Public key row','40 words of 64 bits',sea,teal)
label(366,119,'64 groups',10,True);label(366,134,'per polynomial',9)
save('processing')
start(245)
title('Port allocation and ordering within one bank',10)
for i,s in enumerate(['NTT transfers','Sampler writer','Process or controller']):
 unit(4+144*i,26,136,22,s)
 wire((72+144*i,48),(72+144*i,67))
unit(4,67,424,23,'Select eligible requests and hold the grant for each port',fill=fade)
for j,x in enumerate([74,358]):
 wire((x,90),(x,108))
 unit(x-67,108,134,22,'Port '+('A' if j==0 else 'B')+'   •   two entries',fill=sea,c=teal)
 for i in range(2):unit(x-67+67*i,130,67,21,'Entry '+str(i),sz=8.7)
 wire((x,151),(x,203),both=True)
 label(x+35,177,'92 bits',8.8)
unit(162,110,108,42,'Conflict test','Address, age, type',fade)
wire((141,130),(162,130),both=True);wire((291,130),(270,130),both=True)
wire((216,152),(216,203),c=teal,dash=True);label(247,176,'Issue',9,True,teal)
unit(6,203,420,32,'Dual port coefficient RAM','1,024 words with registered read responses',sea,teal)
save('bankport')
start(400)
title('Level 5 key generation',10)
cols=[60,152,244,336]
for i,x in enumerate(cols):
 label(x+44,34,'Bank '+str(i),10,True)
 frame(x,49,88,304,'white',line)
for j in range(17):
 y=49+19*j
 wire((53,y),(60,y),c='#afbdc7',lw=.45,arrow=False)
 label(27,y,f'{j*64:,}',8.6)
label(27,30,'Word',8.8,True)
def alloc(i,start,end,name,fill=fade,c=ink):
 x=cols[i];y=49+start*19;h=(end-start)*19
 frame(x,y,88,h,fill,c,.8)
 label(x+44,y+h/2,name,9.1,True,c)
for j in range(7):
 i=(j//2)%2;x=cols[i];y=49+19*j
 frame(x,y,88,4.75,teal,teal,.5)
 label(x+44,y+11.7,'s₁ ['+str(j)+']',8.4)
for j in range(8):
 y=49+19*(j+7)
 frame(60,y,88,4.75,teal,teal,.5)
 label(104,y+11.7,'s₂ ['+str(j)+']',8.4)
alloc(0,15,16,'Inverse row')
alloc(1,0,1,'Row sum')
alloc(1,9,14,'Packed t₁\n8 × 40 words\n576 to 895',sea,teal)
alloc(2,0,7,'Transformed\nfirst secret\n7 × 64 words')
alloc(2,8,16,'Low parts t₀\n8 × 64 words',sea,teal)
for j in range(9):alloc(3,j,j+1,'Matrix '+str(j),fade if j%2==0 else 'white')
label(380,262,'Available',9.2,True);label(380,275,'7 spare slots',9.1)
frame(6,369,19,5,teal,teal);label(182,372,'Compact secret occupies the first 16 words of its 64 word slot.',9)
label(212,389,'Addresses mark boundaries. The last word in each bank is 1,023.',9,False,grey)
save('memmap')
start(197)
title('Bank 3 during Level 5 signing',10)
for j in range(17):
 x=13+25.3*j
 wire((x,40),(x,62),arrow=False,c=grey,lw=.55)
 if j<16:label(x+12.65,51,str(j),8.3)
label(216,29,'Sixteen slots available for matrix entries',9.5,True)
frame(13,40,404.8,22,'none',ink)
wire((216,62),(216,98),c=teal)
label(113,80,'After the last matrix read',9.5,True,teal)
for b,e,s,c in [(0,7,'Response z',fade),(7,8,'ĉ',sea),(8,16,'Residuals r₀',fade)]:
 x=13+b*25.3;w=(e-b)*25.3
 frame(x,98,w,34,c)
 label(x+w/2,115,s,10,True)
 label(x+w/2,144,f'{b*64} to {e*64-1:,}' if e-b>1 else '448 to 511',8.6)
label(216,162,'Word addresses',9,True)
label(216,182,'On a retry the matrix producer can reclaim the bank after outstanding transfers finish.',8.6)
save('banklife')
start(225)
title('Verification outcomes for Level 5, group 5',10)
unit(4,30,120,34,'Decode input','Key, signature, message',fade,sz=9.3)
a.add_patch(Polygon([(192,22),(247,47),(192,72),(137,47)],closed=True,ec=ink,fc=sea,lw=.9))
label(192,47,'Checks pass?',8.7,True)
wire((124,47),(137,47))
wire((247,47),(299,47),c=rust)
label(272,38,'No',9,True,rust)
unit(299,30,128,34,'Early rejection','Case 64    2,121 clocks',c=rust)
wire((192,72),(192,96))
label(207,83,'Yes',9,True,teal)
unit(81,96,222,33,'Reconstruct the commitment','Row products, inverse transform and hints',fade)
wire((192,129),(192,149))
a.add_patch(Polygon([(192,149),(249,175),(192,201),(135,175)],closed=True,ec=ink,fc=sea,lw=.9))
label(192,175,'Digest equal?',8.7,True)
wire((135,175),(114,175),c=teal);wire((249,175),(299,175),c=rust)
label(124,166,'Yes',8.5,True,teal);label(273,166,'No',8.5,True,rust)
unit(3,157,111,36,'Accept','Case 62    14,945 clocks',c=teal)
unit(299,157,128,36,'Reject','Case 61    15,154 clocks',c=rust)
label(216,216,'Each count covers one complete request. Interface errors are excluded.',8.7)
save('verifyflow')
start(358)
title('Signing control and the lifetime of an attempt',10)
unit(7,28,259,34,'Decode and transform the secret key','Hash the message and derive the mask seed',fade)
unit(7,85,259,31,'Generate y and form Ay','Retain both parts of each row')
unit(7,137,259,31,'Hash the commitment and sample c','Transform c for the remaining products')
for i,t in enumerate(['Compute z and test its bound','Subtract cs₂ and check the residual','Check ct₀ and the number of hints']):
 y=188+i*40
 unit(7,y,259,23,t,fill=sea,c=teal)
 wire((266,y+11),(287,y+11),c=rust,arrow=False);dot(287,y+11,rust)
for v,w in [(62,85),(116,137),(168,188),(211,228),(251,268),(291,314)]:
 wire((137,v),(137,w))
unit(7,314,259,35,'Pack the accepted signature','Challenge, response and hints',fade)
wire((287,279),(287,157),(314,157),c=rust)
unit(314,132,112,49,'Reject attempt','Drain transfers',c=rust)
wire((370,132),(370,101),(266,101),c=rust)
label(363,76,'Fresh mask indices',9,True,rust)
label(359,213,'Any failed check',9.5,True,rust)
label(360,242,'Keep the key and\nmessage digest',9.3)
label(201,301,'All checks pass',8.7,True,teal)
save('signflow')
start(225)
title('DE1-SoC board and measurement boundary',10)
unit(5,42,75,38,'Host','Benchmark')
frame(239,24,186,69,'white',grey,.85,'--')
label(335,35,'Control logic',9.8,True)
unit(119,50,105,35,'USB Blaster II','JTAG stream',fade)
wire((80,65),(119,65),both=True)
unit(265,50,144,35,'Board controller','Load, run and reply',fade)
wire((224,67),(265,67),both=True)
unit(115,117,85,42,'Input RAM','2,048 × 64')
unit(230,117,86,42,'Dilithium','85 MHz',sea,teal)
unit(342,117,76,42,'Output RAM','1,024 × 64',sz=9.1)
wire((200,138),(230,138));wire((316,138),(342,138))
wire((286,85),(286,100),(156,100),(156,117))
wire((380,117),(380,85))
wire((315,85),(315,107),(270,107),(270,117),both=True,c=teal,dash=True)
unit(6,118,73,39,'PLL','50 to 85 MHz',sz=9.2)
wire((79,138),(95,138),(95,166),(273,166),(273,159),c=teal,dash=True)
for i,(x,w,s) in enumerate([(5,129,'Preload request'),(134,162,'Count core clocks'),(296,129,'Read reply')]):
 unit(x,191,w,25,s,fill=sea if i==1 else 'white',c=teal if i==1 else ink)
save('deployment')
# Separate contiguous runs of observed active clocks, with no smoothing.
def runs(seq):
 prior=False
 for n,x in enumerate(seq+[False],1):
  if x and not prior:left=n
  if prior and not x:yield (left,n-left)
  prior=x
f,aa=plt.subplots(2,1,figsize=(6,3.88))
f.subplots_adjust(left=.165,right=.977,top=.912,bottom=.125,hspace=.69)
for ax,i,title in zip(aa,[2,7],['(a) Key generation, group 3, case 51','(b) Signing, group 5, case 71']):
 t=traces[i]
 for j,ix in enumerate([1,0,2,3,4]):
  ax.broken_barh(list(runs([x[ix] for x in t])),(4-j-.3,.60),facecolors=[blue,blue,green,k,grey][j],edgecolor='none')
 ax.set_yticks(range(5),['Process','NTT','Sampler','Keccak 1','Keccak 0'])
 ax.set_xlim(0,len(t)+1);ax.set_ylim(-.5,4.5)
 ax.tick_params(which='both',left=False,right=False,top=False,pad=4)
 ax.set_xticks(range(0,len(t)+1,2000 if i==2 else 5000))
 ax.xaxis.set_major_formatter(StrMethodFormatter('{x:,.0f}'));ax.set_title(title,pad=6,fontsize=10)
 ax.set_xlabel('Clocks since command acceptance',labelpad=3)
 ax.grid(axis='x',lw=.35,color='#bbbbbb');ax.set_axisbelow(True)
save('timeline')
f,a=plt.subplots(figsize=(6,3.03))
f.subplots_adjust(left=.125,right=.976,top=.815,bottom=.192)
for n,ma,col in [(2,'o',blue),(3,'^',green),(5,'x','#9a4829')]:
 g=[x for x in cases if x[1:3]==(n,1)]
 a.scatter([x[5] for x in g],[x[3]/1000 for x in g],marker=ma,color=col,s=16,lw=.8,label=f'Level {n}',alpha=.84)
a.set_xlabel('Attempts for one accepted signature')
a.set_ylabel('Clock cycles (thousands)')
a.set_xticks([1,3,5,7,9,11,13,15,17,19,21,23]);a.set_xlim(0,24);a.set_ylim(0,225)
a.grid(axis='y',lw=.35,color='#bbbbbb')
a.legend(loc='lower center',bbox_to_anchor=(.5,1.01),ncol=3,fontsize=10,frameon=False)
save('attempts')
f,a=plt.subplots(figsize=(6,2.65))
f.subplots_adjust(left=.126,right=.965,top=.76,bottom=.186)
import numpy as np
for j,(label1,sel,col) in enumerate([('Valid',lambda x:x[4],k),('Invalid with digest',lambda x:not x[4] and x[8],blue),('Early exit',lambda x:not x[8],green)]):
 vals=[mean(x[3] for x in cases if x[1:3]==(n,2) and sel(x)) for n in (2,3,5)]
 bars=a.bar(np.arange(3)+(j-1)*.26,vals,width=.25,color=col,label=label1)
 a.bar_label(bars,labels=[f'{v:,.0f}' for v in vals],padding=2,fontsize=8.5)
a.set_xticks(range(3),['Level 2','Level 3','Level 5']);a.set_ylim(0,16500)
a.yaxis.set_major_formatter(StrMethodFormatter('{x:,.0f}'));a.set_ylabel('Mean clock cycles')
a.legend(loc='lower center',bbox_to_anchor=(.5,1.045),ncol=3,fontsize=9.5,frameon=False)
a.grid(axis='y',lw=.35,color='#bbbbbb');a.set_axisbelow(True)
save('verdicts')
