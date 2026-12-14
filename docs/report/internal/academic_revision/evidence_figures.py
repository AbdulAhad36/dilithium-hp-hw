"""Insert the author's captures into the combined Word edition, retaining the source pixels."""
from copy import deepcopy
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH as Align
from docx.text.paragraph import Paragraph
from PIL import Image

def place_evidence(d, folder):
    source = d.paragraphs
    base = next(p for p in source if p.text.endswith('Signing clocks and the number of attempts for all 180 signatures.'))
    marks = max(map(int,d._element.xpath('//w:bookmarkStart/@w:id')))
    series = {}
    def field(p,instruction):
        el=OxmlElement('w:fldSimple')
        el.set(qn('w:instr'),instruction)
        r=OxmlElement('w:r')
        t=OxmlElement('w:t')
        t.text='0'
        r.append(t)
        el.append(r)
        p._p.append(el)
    def introduce(anchor,name,words):
        nonlocal before
        before=next(p for p in source if p.text.startswith(anchor))
        line=before.insert_paragraph_before(style='Normal')
        pf=line.paragraph_format
        pf.first_line_indent=Pt(0)
        pf.line_spacing=1.5
        pf.space_before=Pt(3)
        pf.space_after=Pt(8)
        pf.keep_with_next=True
        pf.keep_together=True
        line.alignment=Align.JUSTIFY
        left,right=words.split('@')
        line.add_run(left+'Figure ')
        field(line,'REF shot_'+name+r' \h')
        line.add_run(right)
    before=None
    def centred(space=4):
        p=before.insert_paragraph_before()
        p.alignment=Align.CENTER
        pf=p.paragraph_format
        pf.keep_with_next=True
        pf.keep_together=True
        pf.line_spacing=1
        pf.first_line_indent=Pt(0)
        pf.space_before=Pt(0)
        pf.space_after=Pt(space)
        return p
    def panel(label):
        p=centred(3)
        r=p.add_run(label)
        r.bold=True
        r.font.size=Pt(10)
    def picture(code,box,width,desc,row=None,rotation=0):
        path,=folder.glob(code+'*.*')
        with Image.open(path) as img:
            w,h=img.size
        x,y,x1,y1=box or (0,0,w,h)
        assert 0<=x<x1<=w and 0<=y<y1<=h
        p=centred() if row is None else row
        item=p.add_run().add_picture(str(path),width=Cm(width),height=Cm(width*(y1-y)/(x1-x)))
        shape=item._inline
        shape.docPr.set('descr',desc)
        shape.docPr.set('name',path.name)
        # Use native, reversible Word crop and rotation settings.
        fill=shape.xpath('.//pic:blipFill')[0]
        crop=OxmlElement('a:srcRect')
        for a,v in zip('ltrb',(x/w,y/h,1-x1/w,1-y1/h)):
            crop.set(a,str(round(v*100000)))
        fill.insert(1,crop)
        if rotation:
            shape.xpath('.//a:xfrm')[0].set('rot',str(60000*rotation))
    def caption(name,words):
        nonlocal marks
        marks+=1
        elem=deepcopy(base._p)
        before._p.addprevious(elem)
        p=Paragraph(elem,d)
        m=elem.xpath('w:bookmarkStart')[0]
        m.set(qn('w:name'),'shot_'+name)
        m.set(qn('w:id'),str(marks))
        elem.xpath('w:bookmarkEnd')[0].set(qn('w:id'),str(marks))
        p.runs[-1].text='   '+words
        p.paragraph_format.keep_together=True
        p.paragraph_format.keep_with_next=False
        p.paragraph_format.line_spacing=1.05
        p.paragraph_format.space_before=Pt(2)
        p.paragraph_format.space_after=Pt(10)

    introduce('Table  groups the resources by function','timing',
        'The clock and timing reports in @ refer to the same checkpoint. The first gives the period requested of Vivado. The second shows the margin remaining after the final optimisation pass.')
    picture('03_', (387,42,727,128),6.5,'Vivado clock constraint of 5.880 ns, equivalent to 170.068 MHz.')
    picture('02_', (390,36,1268,241),15.7,'Vivado setup, hold and pulse width margins with zero failing endpoints.')
    caption('timing','Clock constraint and timing checks for the Artix-7 core.')

    introduce('The shared datapath accounts','hierarchy',
        'The indentation in @ shows which blocks share a total. For example, the two Keccak cores are included in the hash engine, which in turn contributes to the shared datapath.')
    picture('04_', (292,53,767,448),14.15,'Vivado utilisation by instance. The first row gives the total for the accelerator.')
    caption('hierarchy','LUT and register counts within the hash and sampler hierarchy.')

    introduce('Operation latency and throughput','floor',
        'In @ the Keccak cores occupy the two lower corners. The NTT sits above the main group of memory cells on the right.')
    row=centred(5)
    picture('01_', (608,88,1271,844),6.78,'Occupied sites in the complete Artix-7 device view.',row)
    row.add_run('   ')
    picture('18_', (527,58,1315,959),6.78,'The same device with primitive cells highlighted by function.',row)
    for group in [[('0000FF','Keccak'),('FFA500','Sampling, decoding and writing'),('FF0000','NTT')],
                  [('00EF00','Process'),('FFFF00','Memory and routing'),('FF00FF','Operation controllers')]]:
        leg=centred(1)
        for k,(colour,name) in enumerate(group):
            if k: leg.add_run('     ')
            sw=leg.add_run('  ')
            bg=OxmlElement('w:shd')
            bg.set(qn('w:fill'),colour)
            sw._r.get_or_add_rPr().append(bg)
            leg.add_run(' '+name).font.size=Pt(10)
    caption('floor','Artix-7 placement before and after highlighting the functional units.')

    introduce('A phase locked loop (PLL)','board',
        '@ shows the DE1-SoC used for the physical experiment. The USB cable connects the host to the onboard programming interface. The same connection carries the test requests and replies.')
    picture('16_',None,15.25,'Powered DE1-SoC with the USB Blaster II connected.',rotation=180)
    caption('board','DE1-SoC board and USB connection used for testing.')

    introduce('A Level 5 key generation request illustrates','jtag',
        'The JTAG chain contains two devices. In @ the programming file is assigned to the FPGA. The processor entry is left unselected. The success indicator confirms that the FPGA was configured. The host checks the cryptographic results separately.')
    picture('quartus_programmer',(0,57,1046,524),15.5,'Quartus Programmer showing the processor and FPGA in the JTAG chain and successful FPGA configuration.')
    caption('jtag','Selection of the Cyclone V FPGA in Quartus Programmer.')

    introduce('The focused UVM tests use','score',
        'The two transcript excerpts in @ show how the test reports its result. KG-C02 records the cases checked and the combinations observed. The UVM summary reports warnings, errors and fatal messages separately.')
    picture('13_', (0,51,604,66),14.8,'KG-C02 completion message for all 21 cases.')
    picture('13_', (0,81,346,217),8.48,'UVM summary with zero errors and zero fatal reports.')
    caption('score','Questa transcript at the end of the KG-C02 seed pattern test.')

    introduce('Signing results','keywave',
        'The change in key_type_o in @ marks the switch from public to secret key output. Only a clock edge with both key_valid_o and key_ready_i high transfers a word. The data bus can therefore change between transfers without contributing bytes to either key.')
    picture('10_', (7,145,1258,377),15.85,'Key type, word index and transfer signals in the KeyGen waveform.')
    caption('keywave','Public and secret key transfers at the accelerator interface.')

    introduce('SG-R03 tested','retry',
        'The counters in @ distinguish a retry from a new signing request. The accelerator stays busy while the rejection count advances from zero to four. The fifth attempt starts at the right of the trace.')
    picture('11_', (0,30,1248,250),15.85,'Four rejections and the start of the fifth signing attempt in SG-R02.')
    caption('retry','Signing attempts and mask index during the SG-R02 retries.')

    introduce('VF-C09 exercised','verdict',
        'The six identifiers in @ group the requests into three pairs. Within each pair the first request carries the original message and the second carries the modified message. The receiver reads verify_accept_o when the completion handshake occurs.')
    picture('12_', (0,0,1248,225),15.85,'Completion identifiers zero through five for three pairs of verification requests.')
    caption('verdict','Paired verification requests and response signals in VF-C02.')

    introduce('Coverage of commands, transfers','bins',
        'The expanded list in @ pairs each pattern with a security level. The count beside each pair records how often the scoreboard confirmed that combination. The three entries for the zero seed correspond to Levels 2, 3 and 5.')
    picture('14_', (0,98,595,451),13.9,'Expanded KG-C02 pattern and level cross in Questa, with one observation in each of 21 bins.')
    caption('bins','Questa coverage entries for the KG-C02 seed patterns.')

    introduce('Functional validation on the DE1-SoC','nist',
        'The transcript in @ records two separate checks. The testbench first reports that it has collected the output words. The comparison program then confirms the keys, signatures and verification decisions for all 345 requests. The final lines compare execution times with the earlier board run discussed in Chapter 4.')
    picture('15_', (0,798,881,998),15.8,'End of the simulation, independent comparison of 345 cases and cycle comparison with the board.')
    caption('nist','Complete NIST simulation and independent output comparison.')

    introduce('The board reproduced the published','terminal',
        'The host reports in @ separate the time spent in the core from the time observed over USB. In the first example, 4,741 clocks at 85 MHz correspond to 55.78 µs in the core. In the last panel, a rejected signature earns a pass when rejection is the expected decision.')
    panel('(a) Key generation')
    picture('17_FPGA_Benchmark-kg', (683,58,1160,156),11.9,'JTAG connection check and the first six Level 2 key generation requests.')
    panel('(b) Signing')
    picture('17_FPGA_Benchmark-sg', (683,156,1182,255),12.45,'Signing measurements for Level 5 requests, including the time spent on retries.')
    panel('(c) Verification')
    picture('17_FPGA_Benchmark-vf', (684,43,1298,155),15.35,'Valid and invalid verification cases with their expected verdicts.')
    caption('terminal','Host measurements for the three operations on the DE1-SoC.')

    # Keep the board checks inside 4.4.4, with the captured host results and diagram.
    def locate(text):
        return next(p for p in source if p.text==text)
    start=locate('Functional validation on the DE1-SoC')
    stop=locate('Verification findings')
    anchor=locate('Accounting for the difference in signing cycles')
    section=d._element.body
    moved=list(section)[section.index(start._p):section.index(stop._p)]
    assert len(start._p.xpath('w:pPr/w:numPr'))==1
    start.style='Normal'
    start._p.pPr.remove(start._p.pPr.numPr)
    start.paragraph_format.keep_with_next=True
    start.paragraph_format.space_after=Pt(6)
    start.runs[0].bold=True
    start.runs[0].font.size=Pt(12)
    for node in moved:
        anchor._p.addprevious(node)
    result=next(p for p in source if p.text.startswith('The board reproduced the published'))
    result.runs[-1].text=result.runs[-1].text.replace(' Chapter 4 discusses the execution times of the respective implementations.', ' The next section examines the differences in signing cycles.')
    locate('Complete operation and FPGA validation').runs[0].text='Published vector regression'
    section.remove(next(p._p for p in source if p.text=='Published vector regression' and p.style.name=='Heading 3'))
    intro=next(p for p in source if p.text.startswith('This chapter describes how the ML-DSA accelerator was tested'))
    intro.runs[0].text=intro.runs[0].text.replace('in simulation and on the DE1-SoC board.', 'in simulation. Section 4.4.4 describes the corresponding checks on the DE1-SoC board.')

    # The chapter drafts restart sequences. The assembled copy uses one continuous series.
    for p in d.paragraphs:
        for f in p._p.xpath('w:fldSimple'):
            if f.get(qn('w:instr')).startswith('SEQ Figure '):
                f.set(qn('w:instr'),r'SEQ Figure \* ARABIC')
                key=p._p.xpath('w:bookmarkStart/@w:name')[0]
                series[key]=str(len(series)+1)
                f.find('.//'+qn('w:t')).text=series[key]
    assert len(series)==40
    for f in d._element.body.xpath('.//w:fldSimple'):
        parts=f.get(qn('w:instr')).split()
        if parts[0]=='REF' and parts[1] in series:
            f.find('.//'+qn('w:t')).text=series[parts[1]]
