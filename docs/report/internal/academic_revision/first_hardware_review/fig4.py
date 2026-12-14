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
def box(x,y,w,h,title,sub='',c=k):
 assert not sub.startswith("#")
 a.add_patch(Rectangle((x,y),w,h,lw=.9,ec=c,fc='white',zorder=2))
 label(x+w/2,y+h/2-(7 if sub else 0),title,10,True,c)
 if sub:label(x+w/2,y+h/2+7,sub,9.25,False,c)
def link(x,y,X,Y,bi=False,c=grey):
 a.add_patch(FancyArrowPatch((x,y),(X,Y),arrowstyle='<|-|>' if bi else '-|>',color=c,mutation_scale=9,lw=.9,shrinkA=0,shrinkB=0,zorder=4))
def col(y,w,title,sub,c=k):
 sep=(420-3*w)/2
 for i in range(3):box(6+i*(w+sep),y,w,38,title[i],sub[i],c)
def tri(y,Y,bi=False,xs=(70,216,362)):
 for x in xs:link(x,y,x,Y,bi)
start(342)
box(6,4,420,37,'Command and result interface','Operation, parameter set, identifier, seed and 64 bit streams',blue)
tri(41,61,True)
col(61,128,['Key generation','Signing','Verification'],['Seed to key pair','Message to signature','Message to decision'])
tri(99,118,True)
box(6,118,420,36,'One selected controller','Requests to the shared units and responses to the owner',blue)
tri(154,174,True)
col(174,128,['Hash and sampling','Polynomial arithmetic','Process'],['Keccak pair and decoder','NTT and transfer unit','Rounding, hints and packing'])
tri(212,232,True)
box(6,232,420,36,'Memory router and port schedulers','Sampler writes, NTT transfers and shared Process or controller access',green)
for i in range(4):
 x=6+i*107
 link(x+49.5,268,x+49.5,291,True)
 box(x,291,99,37,f'Bank {i}','1,024 × 92 bits',green)
save('system')
start(207)
box(5,4,422,32,'Input assignment','One message stream at a time, identified by job and core',blue)
for j in range(2):
 x=5+225*j
 link(x+98,36,x+98,56)
 box(x,56,197,39,f'Keccak core {j}','Absorb  •  24 rounds  •  Squeeze')
 link(x+98,95,x+98,116)
box(5,116,422,29,'Round robin selection of one tagged 64 bit word',c=blue)
for j in range(2):link(103+225*j,145,103+225*j,164)
box(5,164,197,39,'Sampling path','Two slots for 64 bit words',green)
box(230,164,197,39,'Raw hash path','Pair words from the same core',green)
save('keccakpath')
start(243)
for i,(x,t) in enumerate([(5,'Context 0'),(230,'Context 1')]):
 box(x,3,197,37,t,'Partial field, count and mode',blue)
 link(x+98,40,x+98,57,True)
box(5,57,422,24,'Tagged input and selection of the sampling rule')
for i,(name,sub) in enumerate([('Matrix','23 bit test'),('Secret','4 bit tests'),('Mask','18 or 20 bits'),('Challenge','Index shuffle')]):
 x=5+108*i
 link(x+49,81,x+49,101)
 box(x,101,98,36,name,sub)
 link(x+49,137,x+49,156)
box(5,156,422,25,'Collect accepted coefficients in order, separately for each context',c=blue)
link(103,181,103,201);link(328,181,328,201)
box(5,201,197,37,'Ordinary polynomial','Four coefficients per RAM word',green)
box(230,201,197,37,'Compact secret','Regroup sixteen signed nibbles',green)
save('sampling')
start(245)
box(5,4,200,37,'Bank reads','Two words for a transform')
box(226,4,201,37,'Small secret input','First stage lookup and regrouping')
for x in (105,326):link(x,41,x,62)
box(5,62,422,34,'Operand selection','Bank data or intermediate words from three queues',blue)
for i in range(4):
 x=5+108*i
 link(x+49,96,x+49,116)
 box(x,116,98,38,'Butterfly '+str(i),'Two DSP blocks')
 link(x+49,154,x+49,172)
box(5,172,422,22,'Result ordering and destination selection',c=blue)
link(105,194,105,210);link(326,194,326,210)
box(5,210,200,31,'Next stage','Return to the three queues',green)
box(226,210,201,31,'Final stage','Write to reserved bank ports',green)
save('nttpath')
start(189)
box(6,4,420,32,'Transfer unit','Read operands, align four coefficient lanes and attach the operation tag',blue)
link(216,36,216,56)
box(6,56,420,36,'Four registered stages','Arithmetic, correction, separation of high and low parts, checks')
tri(92,111)
col(111,128,['Low part or sum','High part','Flags and hints'],['Four values','Variable width fields','Four positions per word'])
tri(149,169)
for x,t in zip((70,216,362),('Polynomial RAM','Bit packer','Reject or encode')):label(x,178,t,10,True,green)
save('processing')
start(217)
col(4,128,['NTT transfers','Sampler writer','Process or controller'],['Client 0','Client 1','Client 2'])
tri(42,62,True)
box(6,62,420,22,'Choose an eligible command for each port group',c=blue)
for i in range(2):
 x=6+224*i
 link(x+98,84,x+98,101,True)
 box(x,101,196,33,'Port '+('A' if i==0 else 'B')+' request queue','Two entries with address and age')
 link(x+98,134,x+98,152,True)
box(6,152,420,23,'Check opposite port conflicts and issue in age order',c=blue)
link(216,175,216,192,True)
box(6,192,420,22,'One bank, two RAM ports and registered read responses',c=green)
save('bankport')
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
