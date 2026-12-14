"""Reuse the original v4 paragraph prototypes in separate review documents."""
import re,sys
from copy import deepcopy
from pathlib import Path
R=Path(__file__).resolve().parent
sys.path.insert(0,str(R.parent))
import build_chapter_01 as b
from docx.oxml import OxmlElement as X
from docx.oxml.ns import qn
from docx.text.run import Run
from docx.shared import Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH as Align
from docx import Document
from docx.oxml import parse_xml
b.ROOT=R
out=R.parents[1]/'output'/'Academic_revision'
out.mkdir(parents=True,exist_ok=True)
b.TABLE_WIDTHS.update(sizes=(3290,1260,2280,2196),objectives=(3560,5466),rates=(1250,1040,1190,1090,4456),encoding=(1850,4110,3066))
b.TABLE_WIDTHS.update(desktop=(1560,960,1680,1530,1480,1816),embedded=(1690,1780,1730,1900,1926),
                      partition=(2410,2560,2220,1836),keys=(800,1480,1830,1620,1610,1686),
                      light=(940,2020,1950,1950,2166),osh=(2300,2310,2110,2306),gap=(3030,2870,3126))
b.TABLE_WIDTHS.update(
    scope=(1750,3520,3756), modules=(1810,2450,4766),
    memtests=(1200,3580,4246), kgcases=(1640,3440,3946),
    kgpack=(1620,3550,3856), sginput=(1610,3420,3996),
    sgstall=(860,1300,1410,1330,1260,2866),
    campaign=(2170,1290,1790,1920,1856),progress=(2270,1460,1560,1700,2036),
    codecov=(3310,1930,1840,1946),nistfull=(860,1120,1470,1000,1030,1810,1736),
    software=(850, 1720, 1780, 1630, 1300, 1746),
    pauses=(1830, 2170, 2460, 2566),
    interfaces=(1770, 4530, 2726),
    ports=(2740,1040,1160,4086),
    maincomp=(1340,1020,940,480,1780,780,1980,2380,660,660,480,680,680),
    rateshw=(1630, 1390, 1400, 1710, 2896),
    hash=(1920, 1380, 1380, 1420, 1500, 1426),
    samples=(2130, 3690, 3206),
    jobs=(2400, 1200, 1660, 1770, 1996),
    issues=(2030, 2210, 850, 3936),
    process=(1910, 3500, 3616),
    map=(1300, 2150, 5576),
    reuse=(785, 4380, 3861),
    keytime=(4360, 1550, 1550, 1566),
    signtime=(4450, 1540, 1540, 1496),
    activity=(1480, 1150, 1080, 1190, 1690, 1180, 1256),
    timing=(2990, 2040, 3996),
    area=(3790, 1470, 1480, 1340, 946),
    detail=(2450, 1120, 1160, 4296),
    cyclone=(2310, 2330, 4386),
    latency=(840, 2940, 1570, 1600, 2076),
    board=(860, 2170, 1800, 2040, 2156),
    signtrace=(3450,1770,1830,1976),
    units=(2540, 1650, 1590, 1680, 1566),
    resources=(1800, 1450, 1200, 1260, 1270, 870, 1176),
    compare=(1410, 1850, 1960, 1990, 1816),
    elapsed=(1670, 2350, 2560, 2446),
    platform=(1800, 1560, 1670, 2230, 1766),
)
def mathrun(parent,text):
    for word in re.split(r'(\b(?:br|ExpandA|ExpandS|ExpandMask|Power2Round|mod|if|or|ROT|HighBits|LowBits|MakeHint|UseHint|SampleInBall|skEncode|pkEncode|w1Encode|wt|tr|pk|sk|sign|rnd|ctx)\b)',text):
        if not word:continue
        r=X('m:r')
        if len(word)>1 and word.isascii() and word.isalnum() and not word.isnumeric():
            prop=X('m:rPr')
            prop.append(X('m:nor'))
            r.append(prop)
        t=X('m:t')
        t.set(qn('xml:space'),'preserve')
        t.text=word
        r.append(t)
        parent.append(r)
def scripted(node,root,kind,val):
    s=X('m:sSub' if kind=='_' else 'm:sSup')
    e=X('m:e')
    mathrun(e,root)
    w=X('m:sub' if kind=='_' else 'm:sup')
    mathrun(w,val)
    s.extend([e,w])
    node.append(s)
def expr(parent,text):
    i=0
    for m in re.finditer(r'(Σ|br|\(ab\)|[^\s])([_^])\{([^{}]+)\}(?:\^\{([^{}]+)\})?',text):
        mathrun(parent,text[i:m.start()])
        base,kind,val,upper=m.groups()
        if base=='Σ':
            node=X('m:nary')
            pr=X('m:naryPr')
            for name,value in [('chr','∑'),('limLoc','undOvr'),('grow','0'),('supHide','0' if upper else '1')]:
                prop=X('m:'+name)
                prop.set(qn('m:val'),value)
                pr.append(prop)
            node.append(pr)
            lo=X('m:sub')
            mathrun(lo,val)
            hi=X('m:sup')
            if upper:mathrun(hi,upper)
            body=X('m:e')
            rem=text[m.end():]
            split=re.search(r' − Σ| \+ s_| \+ E|   \(mod q\)|\.$|,$',rem)
            end=split.start() if split else len(rem)
            expr(body,rem[:end].strip())
            node.extend([lo,hi,body])
            parent.append(node)
            expr(parent,rem[end:])
            return
        assert upper is None
        scripted(parent,base,kind,val)
        i=m.end()
    mathrun(parent,text[i:])
def equation(doc,template,text):
    p=b.clone_paragraph(doc,template)
    p.clear()
    p.alignment=Align.CENTER
    pf=p.paragraph_format
    pf.first_line_indent=Pt(0)
    pf.keep_together=True
    pf.space_after=Pt(7)
    pf.space_before=Pt(1)
    node=X('m:oMath')
    expr(node,text)
    p._p.append(node)
b.add_equation=equation
table=b.add_table
fig=b.add_figure
bib=b.bibliography_entry
def tables(doc,template,key,title,n,rows):
    table(doc,template,key,title,n,rows)
    tab=doc.tables[-1]
    first_numeric={'desktop':2,'embedded':1,'partition':2,'keys':1,'light':1,'osh':1}
    if ch==4:
        first_numeric.update(signtrace=1,software=1,pauses=1,hash=1,jobs=1,keytime=1,signtime=1,activity=2,area=1,latency=2,
                             board=2,units=1,resources=2,compare=1,elapsed=1,platform=2)
        if key=='interfaces':
            for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
                node.set(qn('w:instr'),r'SEQ Table \r 13 \* ARABIC')
    if ch==5:
        first_numeric.update(campaign=1,sgstall=1,progress=1,codecov=1,nistfull=1)
        if key=='scope':
            for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
                node.set(qn('w:instr'),r'SEQ Table \r 38 \* ARABIC')
    if key=='desktop' and ch==3:
        for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
            node.set(qn('w:instr'),r'SEQ Table \r 6 \* ARABIC')
    for i,row in enumerate(tab.rows):
        for j,cell in enumerate(row.cells):
            if ch in (3,4,5):
                para=cell.paragraphs[0]
                para.paragraph_format.keep_with_next=(i<len(tab.rows)-1)
                if ch==4 and ((key=='detail' and j in (1,2)) or (key=='issues' and j==2) or (key=='rateshw' and j in (1,2,3))):para.alignment=Align.RIGHT
                if j>=first_numeric.get(key,100):para.alignment=Align.RIGHT
            if key in ['parameters','sizes'] and j or key=='rates' and j in (1,2,3):
                cell.paragraphs[0].alignment=Align.RIGHT
    if key=='parameters' and ch==2:
        for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
            node.set(qn('w:instr'),r'SEQ Table \r 3 \* ARABIC')
def picture(doc,template,key,title,n):
    fig(doc,template,key,title,n+21 if ch==5 else n+4 if ch==4 else n)
    if ch==5 and key=='uvmflow':
        for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
            node.set(qn('w:instr'),r'SEQ Figure \r 22 \* ARABIC')
    if ch==4 and key=='system':
        for node in doc.paragraphs[-1]._p.xpath('.//w:fldSimple'):
            node.set(qn('w:instr'),r'SEQ Figure \r 5 \* ARABIC')
    doc.inline_shapes[-1]._inline.docPr.set('descr',title)
def citation(doc,example,entry):
    bib(doc,example,entry)
    p=doc.paragraphs[-1]
    p.paragraph_format.keep_together=True
    if ch in (3,4,5):
        p.paragraph_format.space_after=Pt(2)
        p.paragraph_format.line_spacing=1.2
    for t in p._p.xpath('.//w:hyperlink/w:r/w:t'):
        if 'www.nist.gov' in entry:t.text='NIST'
        if 'eprint.iacr.org' in entry:t.text='IACR ePrint'
b.add_table=tables
b.add_figure=picture
b.bibliography_entry=citation
raw=b.prose
def prose(doc,source,text,tn,fn=None):
    if ch==2:tn={k:n+2 for k,n in tn.items()}
    if ch==3:tn={k:n+5 for k,n in tn.items()}
    if ch==4:
        tn={k:n+12 for k,n in tn.items()}
        fn={k:n+4 for k,n in (fn or {}).items()}
    if ch==5:
        tn={k:n+37 for k,n in tn.items()}
        fn={k:n+21 for k,n in (fn or {}).items()}
    return raw(doc,source,text,tn,fn)
b.prose=prose
def numbered(doc,template,key,title,n,rows):
    tables(doc,template,key,title,n+2 if ch==2 else n+5 if ch==3 else n+12 if ch==4 else n+37 if ch==5 else n,rows)
b.add_table=numbered
subs='₀₁₂₃₄₅₆₇₈₉ⱼ'
sups='⁰¹²³⁴⁵⁶⁷⁸⁹⁻ᵈᵇⁿ'
tab=str.maketrans(subs+sups,'0123456789j0123456789−dbn')
def inline(p):
    for run in p.runs:
        parts=re.split('(['+subs+']+|['+sups+']+|ℤq|‖∞)',run.text)
        if len(parts)==1:continue
        last=run
        run.text=parts[0]
        for val in parts[1:]:
            if not val:continue
            if val in ('ℤq','‖∞'):
                last.add_text(val[0])
                val=val[1]
            prior=last
            last=Run(deepcopy(run._r),p)
            prior._r.addnext(last._r)
            last.text=val.translate(tab)
            if val[0] in subs+'q∞' and (val[0] in subs or val in ('q','∞')):last.font.subscript=True
            elif val[0] in sups:last.font.superscript=True
def hardware_layout(doc):
    from docx.enum.section import WD_ORIENT
    from docx.shared import Twips
    ports=doc.tables[1]
    for i,row in enumerate(ports.rows):
        for j,cell in enumerate(row.cells):
            p=cell.paragraphs[0]
            p.paragraph_format.keep_with_next=False if i>0 else True
            if j in (1,2):p.alignment=Align.CENTER
            if i and j in (0,1,2) and ',' in p.text:
                for rr in p.runs:rr.text=rr.text.replace(', ', '\n')
            elif i and j==0:
                for rr in p.runs:rr.text=rr.text.replace(', ', '\n')
    main=doc.tables[-2]
    assert len(main.columns)==13 and len(main.rows)==23
    for tag in main._tbl.tblPr.xpath('./w:tblCellMar/*'):
        tag.set(qn('w:w'),str(34 if tag.tag in (qn('w:left'),qn('w:right')) else 39))
    for i,row in enumerate(main.rows):
        for j,cell in enumerate(row.cells):
            p=cell.paragraphs[0]
            p.alignment=Align.CENTER if not i or j in (1,2,3) else Align.LEFT if not j else Align.RIGHT
            for rr in p.runs:
                rr.text=rr.text.replace('~','\n')
                rr.font.size=Pt(8.4)
                if i>=20:rr.bold=True
    for first in [1,4,8,11,14,17,20]:
        for j in [0,1,2,5]+([] if first==4 else [8,9,10,11,12]):
            for off in [1,2]:
                cell=main.cell(first+off,j)
                assert cell.text==main.cell(first,j).text
                cell.text=''
            merged=main.cell(first,j).merge(main.cell(first+2,j))
            for extra in merged.paragraphs[1:]:
                if not extra.text:extra._p.getparent().remove(extra._p)
    for row in main.rows:
        for c in row.cells:
            for sub in c.paragraphs:
                sub.paragraph_format.line_spacing=Pt(10.6)
                sub.paragraph_format.space_after=Pt(0)
                sub.paragraph_format.space_before=Pt(0)
    caption=next(p for p in doc.paragraphs if p._p.xpath('./w:bookmarkStart[@w:name="ch1_maincomp"]'))
    note=next(p for p in doc.paragraphs if p.text.startswith('Order within each group'))
    note.paragraph_format.space_before=Pt(5)
    note.paragraph_format.space_after=Pt(0)
    note.paragraph_format.line_spacing=1.05
    for r1 in note.runs:r1.font.size=Pt(9)
    def transition(anchor,landscape):
        sec=doc.add_section()
        p=doc.paragraphs[-1]
        p.paragraph_format.space_after=p.paragraph_format.space_before=Pt(0)
        p.paragraph_format.line_spacing=Pt(1)
        for x in sec._sectPr.xpath('./w:pgNumType'):x.getparent().remove(x)
        sec.orientation=WD_ORIENT.LANDSCAPE if landscape else WD_ORIENT.PORTRAIT
        sec.page_width=Twips(16838 if landscape else 11906)
        sec.page_height=Twips(11906 if landscape else 16838)
        if landscape:anchor._p.addprevious(p._p)
        else:anchor._p.addnext(p._p)
    transition(caption,True)
    transition(note,False)
for ch in (map(int,sys.argv[1:]) if len(sys.argv)>1 else (1,2,3)):
    name=f'Chapter_{ch:02}'+('_Hardware' if ch==4 else '')
    path=out/(name+'.docx')
    b.build_chapter(ch,R/(name+'.md'),path)
    doc=Document(path)
    for p in doc.paragraphs:
        if p.text in ("Computational implications for hardware","Architectural contributions","Performance limits and further work"):p.paragraph_format.page_break_before=True
        inline(p)
        if p._p.xpath('./m:oMath'):continue
        p.paragraph_format.widow_control=True
    for table_ in doc.tables:
        for row in table_.rows:
            for cell in row.cells:inline(cell.paragraphs[0])
    if ch==4:hardware_layout(doc)
    doc.save(path)
