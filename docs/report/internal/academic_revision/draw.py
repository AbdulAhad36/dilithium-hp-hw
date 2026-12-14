"""Internal line drawings for the two Word review copies."""
import os, sys
from pathlib import Path
here=Path(__file__).resolve().parent
sys.path.append(str(here.parent/'.tools'))
os.environ['MPLCONFIGDIR']=str(here.parent/'.mpl')
import matplotlib
matplotlib.use('Agg')
import scienceplots
from matplotlib import pyplot as plt
from matplotlib.patches import Rectangle, Circle, FancyArrowPatch
plt.style.use(['science','ieee','no-latex'])
plt.rcParams.update({'font.family':'Times New Roman','mathtext.fontset':'stix','text.usetex':False})
ink='#142331'
def start(h):
    global fig,ax
    fig=plt.figure(figsize=(6,h/72))
    ax=fig.add_axes([0,0,1,1],xlim=(0,432),ylim=(h,0))
    ax.axis('off')
def save(key):
    (here/'figures').mkdir(exist_ok=True)
    fig.savefig(here/'figures'/f'{key}.png',dpi=360,facecolor='white',pad_inches=0,bbox_inches=None)
    plt.close(fig)
def label(x,y,s,size=10,weight='normal',align='center'):
    ax.text(x,y,s,ha=align,va='center',color=ink,fontsize=size,fontweight=weight,linespacing=1.08,zorder=5)
def line(*p,arrow=True):
    ax.plot(*zip(*p),lw=.9,color=ink,linestyle="-",solid_capstyle='butt',zorder=1)
    if arrow:
        ax.add_patch(FancyArrowPatch(p[-2],p[-1],shrinkA=0,shrinkB=0,arrowstyle='-|>',mutation_scale=8,color=ink,lw=.9,zorder=1))
def box(x,y,w,h,s,size=10):
    ax.add_patch(Rectangle((x-w/2,y-h/2),w,h,edgecolor=ink,lw=.9,fc='white',zorder=2))
    label(x,y,s,size)
def circle(x,y,s,r=8):
    ax.add_patch(Circle((x,y),r,ec=ink,fc='white',lw=.9,zorder=3))
    label(x,y,s,11)
def dot(x,y):
    ax.add_patch(Circle((x,y),1.65,fc=ink,zorder=4))

start(153)
label(125,9,'Absorb two padded blocks',11,'bold')
label(343,9,'Squeeze two output blocks',11,'bold')
label(7,72,'Rate',10,align='left')
label(7,107,'Capacity',10,align='left')
for i,x in enumerate([83,188]):
    label(x,35,'Block '+str(i+1))
    line((x,43),(x,64))
    circle(x,72,'+')
for x in [123,228,332]:
    box(x,89.5,32,63,'$f$',13)
for y in [72,107]:
    line((51,y),(75 if y==72 else 107,y))
    line((139,y),(180 if y==72 else 212,y))
    line((244,y),(316,y))
    line((348,y),(397,y),arrow=False)
for x,i in [(280,1),(391,2)]:
    dot(x,72)
    line((x,72),(x,44))
    label(x,35,'Output '+str(i))
for x in [83,188]:
    line((x+8,72),(x+24,72))
    # Capacity bypasses the XOR, remaining internal.
label(216,140,'Circled + denotes XOR. Each f applies all 24 rounds to the entire state.',9.6)
save('sponge')

start(129)
for shift,title in [(0,'Forward (Cooley–Tukey)'),(202,'Inverse (Gentleman–Sande)')]:
    label(shift+(120 if shift else 100),11,title,10.5,'bold')
    def p(x,y):return (x+shift,y)
    for y,s,op,out in [(41,'u','+','$u+\\theta v$' if not shift else '$u+v$'),(100,'v','−','$u-\\theta v$' if not shift else '$\\theta^{-1}(u-v)$')]:
        label(*p(10,y),'$'+s+'$',12)
        if not shift and y==100:
            line(p(19,y),p(28,y))
            box(*p(43,y),30,20,'$\\times\\theta$',11)
            line(p(58,y),p(112,y))
        else:
            line(p(19,y),p(112,y))
        dot(*p(70,y))
        line(p(70,y),p(115,94 if y==41 else 47))
        circle(*p(120,y),op)
        if shift and y==100:
            line(p(128,y),p(135,y))
            box(*p(151,y),32,20,'$\\times\\theta^{-1}$',10)
            line(p(167,y),p(174,y))
        else:
            line(p(128,y),p(174 if shift else 163,y))
        label(*p(202 if shift else 186,y),out,10.5)
save('butterflies')

start(178)
box(65,50,116,39,'Expand seed $\\xi$ with\n$k$ and $\\ell$')
box(209,24,106,33,'Matrix $T(A)$')
box(209,77,106,34,'Secrets $s_1$, $s_2$')
box(355,50,132,50,'Form $As_1 + s_2$\nand round')
line((123,40),(136,40),(136,24),(156,24))
line((123,60),(136,60),(136,77),(156,77))
label(145,14,'$\\rho$')
label(146,67,'$\\rho\\prime$')
line((262,24),(274,24),(274,39),(289,39))
line((262,77),(274,77),(274,62),(289,62))
box(355,147,132,38,'Encode public key\nfrom $\\rho$ and $t_1$')
box(209,147,106,38,'Hash public key\nto obtain $tr$')
box(65,147,116,38,'Encode private key\n$\\rho,K,tr,s_1,s_2,t_0$')
line((355,75),(355,128))
label(366,110,'$t_1$')
line((289,147),(262,147))
line((156,147),(123,147))
line((316,75),(316,109),(107,109),(107,128))
label(286,99,'$t_0$')
line((209,94),(209,117),(85,117),(85,128))
line((40,69.5),(40,128))
label(23,97,'$\\rho,K$')
save('keys')

start(219)
box(177,17,278,27,'Retain key data, $\\mu$ and $\\rho\\prime\\prime$ across attempts. Start at $\\kappa=0$.')
box(177,61,278,30,'Expand $y$ at $\\kappa$, form $Ay$ and extract its high parts.')
box(177,105,278,30,'Derive $D$ and $c$, then check the bounds on $z$ and $r_0$.')
box(177,151,278,30,'Form $ct_0$ and $h$. Check the product bound and hint weight.')
box(177,198,175,28,'Encode $D$, $z$ and $h$ as the signature.')
for a,b in [(30.5,46),(76,90),(120,136),(166,184)]:line((177,a),(177,b))
for y in [105,151]:
    line((316,y),(383,y),arrow=False)
    label(346,y-8,'Reject',9.5)
    label(195,y+23,'Pass',9.5)
dot(383,105)
line((383,151),(383,76))
box(383,61,87,30,'$\\kappa\\,\\leftarrow\\,\\kappa+\\ell$',11)
line((339.5,61),(316,61))
save('retries')
