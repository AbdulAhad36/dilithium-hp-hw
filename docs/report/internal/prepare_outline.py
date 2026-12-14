"""Reproduce the chapter removal and a separate four page planning document from v4."""
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile
from lxml import etree as ET
from docx import Document
from docx.oxml.ns import qn

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "template" / "reference_readonly.docx"
V4 = ROOT.parent / "Dilithium_MidYear_Report_v4_keccak_comparison.docx"
OUT = ROOT.parent / "output" / "Thesis_Outline_v2.docx"
ORIGINAL = "3b9b1b67ad382f2ae3e75c74321daa5f7ddcbd696c98247c017cad4b4228a693"
NS = {"w": qn("w:t")[1:].split("}")[0], "r": qn("r:id")[1:].split("}")[0]}

OUTLINE = [
    ("Introduction and Motivation", [
        ("Security requirements", "A firmware update illustrates three distinct questions. Who released it? Has it changed? Does its content need to remain private?"),
        ("Cryptographic mechanisms", "Identify the roles of encryption, authentication codes, hash functions, key establishment and digital signatures."),
        ("Public key cryptography", "Explain how a verifier can check a signature without holding the signing key. Establish why the verifier must trust the public key."),
        ("The quantum threat", "Distinguish attacks on factoring and discrete logarithms from quantum search. Explain how the threat to a signature differs from the threat to a recorded ciphertext."),
        ("Evolution of the standards", "Trace the NIST selection process. Relate Kyber, Dilithium, SPHINCS+ and Falcon to their intended uses and the status of each standard."),
        ("Research question and scope", "How much can FPGA acceleration reduce ML-DSA latency and increase throughput over software on general purpose processors or embedded systems? Compare each operation under equivalent conditions."),
    ]),
    ("Dilithium and the ML-DSA Standard", [
        ("From CRYSTALS-Dilithium to FIPS 204", "Identify the algorithm revision, parameter sets, interfaces and key and signature sizes used throughout the thesis."),
        ("Mathematical basis and security", "Relate polynomial arithmetic, short secrets and the public key equation to the problems on which the security argument relies."),
        ("Hashing, sampling and polynomial arithmetic", "Follow the conversion from a seed to coefficients. Explain where SHAKE, sampling, the number theoretic transform and rounding enter the calculation."),
        ("Key generation, signing and verification", "Trace the three algorithms with consistent notation. Explain why signing may repeat and why a verifier may reject early."),
        ("Software implementation", "Compare the structure of the reference C implementation with vectorised software. Identify the data dependencies and memory accesses that constrain parallel execution."),
        ("Motivation for hardware", "Match candidate hardware operations to specific software costs. Identify where transfer overhead or a small workload could limit the benefit."),
    ]),
    ("Literature Review", [
        ("Scope and method", "Define the criteria for selecting complete Dilithium implementations. Record the algorithm revision, device, workload and measurement boundary for each study."),
        ("Software implementations", "Select comparable software on general purpose processors or embedded systems. Check the processor clock, compiler options, algorithm version and measured work before comparing its latency with the FPGA."),
        ("Early hardware designs and processor support", "Identify which operations moved into programmable logic and which still ran on a processor. Account for that division in the comparison."),
        ("Complete FPGA architectures", "Compare resource sharing, polynomial scheduling, sampling and memory access. Explain how each design addressed a limitation of earlier work."),
        ("LightHD and recent ML-DSA designs", "Separate resources for key generation and signing from the cost of a combined core. Compare results on other FPGA families in a separate table."),
        ("Research gap", "Identify the tradeoffs that remain after accounting for the workload and platform. Translate the strongest evidence into questions that the proposed design can test."),
    ]),
    ("FPGA Architecture and Verification", [
        ("Design objectives and system architecture", "Explain how the design targets high performance through parallel work and scheduling. Assess the resources required to sustain that performance."),
        ("Keccak, sampling, NTT and Process", "Give each engine its own architecture diagram, schedule, integration details and comparison of measured cycles and area where comparable evidence exists."),
        ("Memory organisation and control", "Trace the four banks and show how each controller schedules reads, computation and writes. Explain the effects of stalls and signing retries."),
        ("Implementation and performance", "Compare the core with software and published FPGA designs where the workloads match. Separate simulated cycles, routed timing, calculated rates and board measurements."),
        ("Verification method", "Trace one case from its reference data through the UVM driver, monitor and scoreboard to the coverage model."),
        ("Verification results by operation", "Report KeyGen, Sign and Verify separately. Distinguish cases checked, plan tests completed, functional bins exercised and code coverage."),
        ("Conclusions and further work", "Answer the research question, state the remaining limitations and identify the next measurements or design changes that would resolve them."),
    ]),
]

def digest(p):
    return sha256(p.read_bytes()).hexdigest()

def nodes(x, expr):
    return x.xpath(expr, namespaces=NS)

def encode(x):
    return ET.tostring(x, encoding="UTF-8", xml_declaration=True, standalone=True)

def text(p):
    return "".join(nodes(p, ".//w:t/text()"))

def clear_field(paragraphs, keep_ref=False):
    """Keep the live Word field, removing cached links into deleted chapters."""
    first, last = paragraphs[0], paragraphs[-1]
    for link in nodes(first, "./w:hyperlink"):
        first.remove(link)
    if keep_ref:
        link = deepcopy(nodes(last, "./w:hyperlink")[0])
        label, page = nodes(link, ".//w:t")
        label.text, page.text = "1. References", "2"
        first.append(link)
    first.append(deepcopy(last[-1]))
    for p in paragraphs[1:]:
        p.getparent().remove(p)

def remove_chapters(body, p):
    assert [text(p[i]) for i in (107,136,152,219,281)] == [f"Chapter {i}" for i in range(1,6)]
    assert text(p[289]).startswith("Appendix A") and text(p[298]) == "References"
    for el in list(body)[body.index(p[107]):body.index(p[289])]:
        body.remove(el)
    clear_field(nodes(body, "./w:sdt/w:sdtContent/w:p"), True)
    for block in [p[31:57],p[59:69]]:
        clear_field(block)
    assert len(nodes(body,'.//w:instrText')) == 3
    assert len(nodes(body,'.//w:sectPr')) == 2
    assert len(nodes(body,'.//w:tbl')) == 2
    assert set(nodes(body,'.//w:hyperlink/@w:anchor')) <= set(nodes(body,'.//w:bookmarkStart/@w:name'))

def make_outline(body, p):
    # An excerpt of the body section only. No outdated abstract or unverified declarations.
    for el in list(body)[:-1]:
        body.remove(el)
    def add(index, value, new_page=False):
        para = deepcopy(p[index])
        for mark in nodes(para, './w:bookmarkStart | ./w:bookmarkEnd'):
            para.remove(mark)
        runs = nodes(para,'.//w:t')
        assert len(runs) == 1
        runs[0].text = value
        if new_page:
            prop = nodes(para,'./w:pPr')[0]
            prop.insert(1, ET.Element(qn('w:pageBreakBefore')))
        body.insert(len(body)-1,para)
    for num,(title,sections) in enumerate(OUTLINE,1):
        add(107, f"Chapter {num}",num>1)
        add(137,title)
        for heading,question in sections:
            add(109,heading)
            add(110,question)
    assert len(nodes(body,'.//w:pStyle[@w:val="Heading1"]')) == 4

def build(target, operation):
    with ZipFile(BASE) as original:
        doc = ET.fromstring(original.read('word/document.xml'))
        body = doc.find(qn('w:body'))
        operation(body, nodes(body, './w:p'))
        rels = ET.fromstring(original.read('word/_rels/document.xml.rels'))
        used = set(nodes(body,'.//@r:embed | .//@r:id'))
        drop = set()
        for rel in list(rels):
            if rel.get('Type').endswith('/image') and rel.get('Id') not in used:
                drop.add("word/"+rel.get('Target'))
                rels.remove(rel)
        types = ET.fromstring(original.read('[Content_Types].xml'))
        for node in list(types):
            if node.get("PartName","").lstrip('/') in drop:
                types.remove(node)
        edits = {'word/document.xml':encode(doc),'word/_rels/document.xml.rels':encode(rels)}
        if len(types) != len(ET.fromstring(original.read('[Content_Types].xml'))):
            edits['[Content_Types].xml'] = encode(types)
        props = ET.fromstring(original.read('docProps/app.xml'))
        for el in list(props):
            if ET.QName(el).localname in {'Pages','Words','Paragraphs','Characters','CharactersWithSpaces','Lines','HeadingPairs','TitlesOfParts'}:
                props.remove(el)
        edits['docProps/app.xml']=encode(props)
        tmp = ROOT / "template" / (target.stem+"_check.docx")
        with ZipFile(tmp, 'w') as dest:
            for part in original.infolist():
                if part.filename not in drop:
                    dest.writestr(deepcopy(part),edits.get(part.filename,original.read(part)))
        with ZipFile(tmp) as result:
            assert result.testzip() is None
            for part in result.namelist():
                if part not in edits:
                    assert result.read(part) == original.read(part)
        check = Document(tmp)
        print(target.name, len(check.sections), 'sections,', len(check.tables),'tables,',len(check.inline_shapes),'images')
        if target.exists() and digest(target) == digest(tmp):
            tmp.unlink()
        elif (target == V4 and digest(target)==ORIGINAL) or (target == OUT and
              (not target.exists() or digest(target)=="d7c876b5fe802e815f842c8a22edf2c34e1ae3ddabe593521c755b0d53aec75b")):
            tmp.replace(target)
        else:
            raise RuntimeError(f"Protected later edits in {target}. Inspect {tmp} manually.")

if __name__ == '__main__':
    assert digest(BASE) == ORIGINAL
    build(OUT, make_outline)
    build(V4, remove_chapters)
