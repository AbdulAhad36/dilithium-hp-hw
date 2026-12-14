"""Build the Chapter 1 review copy using the approved v4 Word styles."""

import re
from copy import deepcopy
from pathlib import Path

from docx import Document
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.opc.constants import RELATIONSHIP_TYPE
from docx.text.paragraph import Paragraph
from docx.shared import Inches, Pt, Twips

from prepare_outline import BASE, ORIGINAL, OUT, digest

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "CHAPTER_01.md"
TARGET = ROOT.parent / "output" / "Thesis_Chapter_01.docx"
TABLE_WIDTHS = {
    "mechanisms": (2110, 3390, 3526),
    "standards": (1410, 2160, 3120, 2336),
    "parameters": (3782, 1748, 1748, 1748),
    "primitives": (2016, 3770, 3240),
    "checks": (2080, 2946, 4000),
    "example": (5160, 2366, 1500),
}


def element(tag, **attributes):
    node = OxmlElement(f"w:{tag}")
    for key, value in attributes.items():
        node.set(qn(f"w:{key}"), str(value))
    return node


def clone_paragraph(doc, source):
    node = deepcopy(source._p)
    for child in list(node):
        if child.tag not in (qn("w:pPr"), qn("w:r")):
            node.remove(child)
    doc._body._body.sectPr.addprevious(node)
    return Paragraph(node, doc._body)


def prose(doc, source, text, table_numbers, figure_numbers=None):
    para = clone_paragraph(doc, source)
    parts = re.split(r"\{ref:([a-z]+)\}", text)
    para.runs[0].text = parts[0]
    for key, tail in zip(parts[1::2], parts[2::2]):
        if key in table_numbers:
            para.add_run("Table ")
            number = table_numbers[key]
        else:
            para.add_run("Figure ")
            number = figure_numbers[key]
        field(para, f"REF ch1_{key} \\h", number)
        para.add_run(tail)
    return para


def field(para, instruction, value):
    node = element("fldSimple", instr=instruction)
    run = element("r")
    text = element("t")
    text.text = str(value)
    run.append(text)
    node.append(run)
    para._p.append(node)


def add_table(doc, caption_template, key, title, number, rows):
    caption = clone_paragraph(doc, caption_template)
    for run in caption.runs[1:]:
        caption._p.remove(run._r)
    caption.paragraph_format.keep_with_next = True
    caption._p.append(element("bookmarkStart", id=number, name=f"ch1_{key}"))
    field(caption, "SEQ Table \\* ARABIC", number)
    caption._p.append(element("bookmarkEnd", id=number))
    caption.add_run("   " + title + ".")

    widths = TABLE_WIDTHS[key]
    table = doc.add_table(rows=len(rows), cols=len(widths))
    table.autofit = False
    table._tbl.tblPr.find(qn("w:tblW")).set(qn("w:type"), "dxa")
    table._tbl.tblPr.find(qn("w:tblW")).set(qn("w:w"), str(sum(widths)))
    borders = element("tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        borders.append(element(edge, val="single", sz=2, color="BFBFBF"))
    table._tbl.tblPr.insert_element_before(borders, "w:tblLayout")
    margins = element("tblCellMar")
    for edge in ("top", "bottom", "left", "right"):
        margins.append(element(edge, w=50 if edge in ("top", "bottom") else 90, type="dxa"))
    table._tbl.tblPr.append(margins)
    for column, width in zip(table.columns, widths):
        column.width = Twips(width)

    for index, (row, values) in enumerate(zip(table.rows, rows)):
        assert len(values) == len(widths)
        props = row._tr.get_or_add_trPr()
        props.append(element("cantSplit"))
        if index == 0:
            props.append(element("tblHeader"))
        for column_index, (cell, value, width) in enumerate(zip(row.cells, values, widths)):
            cell.width = Twips(width)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            para = cell.paragraphs[0]
            para.alignment = WD_ALIGN_PARAGRAPH.LEFT
            if key == "parameters" and column_index:
                para.alignment = WD_ALIGN_PARAGRAPH.RIGHT
            if key == "example" and column_index:
                para.alignment = WD_ALIGN_PARAGRAPH.CENTER
            fmt = para.paragraph_format
            fmt.first_line_indent = Pt(0)
            fmt.space_before = fmt.space_after = Pt(0)
            fmt.line_spacing = 1
            fmt.keep_with_next = index < len(rows) - 1
            run = para.add_run(value)
            run.font.name = "Times New Roman"
            run.font.size = Pt(9)
            run.bold = index == 0


def add_figure(doc, caption_template, key, title, number):
    picture = doc.add_paragraph()
    picture.alignment = WD_ALIGN_PARAGRAPH.CENTER
    picture.paragraph_format.keep_with_next = True
    shape = picture.add_run().add_picture(str(ROOT / "figures" / f"{key}.png"), width=Inches(6.0))
    shape._inline.docPr.set("descr", "Three flows showing input, preparation, polynomial work and output for ML-DSA.")
    caption = clone_paragraph(doc, caption_template)
    for run in caption.runs[1:]:
        caption._p.remove(run._r)
    caption._p.append(element("bookmarkStart", id=100 + number, name=f"ch1_{key}"))
    field(caption, "SEQ Figure \\* ARABIC", number)
    caption._p.append(element("bookmarkEnd", id=100 + number))
    caption.add_run("   " + title + ".")


def add_equation(doc, body_template, text):
    para = clone_paragraph(doc, body_template)
    para.clear()
    para.alignment = WD_ALIGN_PARAGRAPH.CENTER
    para.paragraph_format.keep_together = True
    para.paragraph_format.first_line_indent = Pt(0)
    math = OxmlElement("m:oMath")

    def add_math_text(parent, value):
        run = OxmlElement("m:r")
        content = OxmlElement("m:t")
        content.set(qn("xml:space"), "preserve")
        content.text = value
        run.append(content)
        parent.append(run)

    position = 0
    for match in re.finditer(r"(\S)([_^])\{([^{}]+)\}", text):
        if position < match.start():
            add_math_text(math, text[position:match.start()])
        base, operator, value = match.groups()
        tag = "sub" if operator == "_" else "sup"
        scripted = OxmlElement("m:sSub" if operator == "_" else "m:sSup")
        base_node = OxmlElement("m:e")
        script_node = OxmlElement(f"m:{tag}")
        add_math_text(base_node, base)
        add_math_text(script_node, value)
        scripted.extend((base_node, script_node))
        math.append(scripted)
        position = match.end()
    if position < len(text):
        add_math_text(math, text[position:])
    para._p.append(math)


def bibliography_entry(doc, example, entry):
    number, citation, url = re.fullmatch(r"(\[\d+\]) (.+) (https://\S+)", entry).groups()
    para = clone_paragraph(doc, example)
    para.runs[0].text = number + "  "
    para.runs[1].text = citation + " "
    link = element("hyperlink")
    link.set(qn("r:id"), para.part.relate_to(url, RELATIONSHIP_TYPE.HYPERLINK, is_external=True))
    run = element("r")
    run.append(element("rPr"))
    run[0].append(element("rStyle", val="Hyperlink"))
    text = element("t")
    if url.startswith("https://doi.org/"):
        text.text = url
    elif "nist.gov" in url:
        text.text = "NIST CSRC"
    elif "github.com" in url:
        text.text = "GitHub"
    else:
        text.text = "Author copy"
    run.append(text)
    link.append(run)
    para._p.append(link)


def build_chapter(chapter, source, target):
    assert digest(BASE) == ORIGINAL
    templates = Document(BASE).paragraphs
    doc = Document(OUT)
    doc._body.clear_content()
    doc.core_properties.title = f"Hardware Design and Verification of Dilithium — Chapter {chapter}"
    doc.core_properties.keywords = "ML-DSA, FIPS 204, FPGA, Dilithium"
    lines = source.read_text(encoding="utf-8").strip().split("\n\n")
    title = lines.pop(0).removeprefix("# ")
    doc.core_properties.subject = title
    if chapter != 1:
        numbering = doc.part.numbering_part.element.num_lst[0]
        assert numbering.get(qn("w:numId")) == "1"
        override = element("lvlOverride", ilvl=0)
        override.append(element("startOverride", val=chapter))
        numbering.append(override)
    captions = re.findall(r"^\{table:([a-z]+)\}", "\n\n".join(lines), re.MULTILINE)
    table_numbers = {key: number for number, key in enumerate(captions, 1)}
    captions = re.findall(r"^\{figure:([a-z]+)\}", "\n\n".join(lines), re.MULTILINE)
    figure_numbers = {key: number for number, key in enumerate(captions, 1)}
    prose(doc, templates[107], f"Chapter {chapter}", table_numbers)
    prose(doc, templates[137], title, table_numbers)

    in_references = False
    after_table = False
    for block in lines:
        if block == "## References":
            heading = prose(doc, templates[298], "References", table_numbers)
            heading.paragraph_format.page_break_before = True
            heading._p.get_or_add_pPr().get_or_add_numPr().get_or_add_numId().val = 0
            in_references = True
        elif in_references:
            bibliography_entry(doc, templates[299], block)
        elif block.startswith("### "):
            heading = prose(doc, templates[229], block.removeprefix("### "), table_numbers)
            heading.paragraph_format.space_before = Pt(14)
            heading.paragraph_format.space_after = Pt(8)
        elif block.startswith("## "):
            heading = prose(doc, templates[109], block.removeprefix("## "), table_numbers)
            heading.paragraph_format.space_before = Pt(20)
            heading.paragraph_format.space_after = Pt(12)
        elif block.startswith("{table:"):
            caption, *rows = block.splitlines()
            key, caption = re.fullmatch(r"\{table:([a-z]+)\} (.+)", caption).groups()
            values = [[value.strip() for value in row.strip("|").split("|")] for row in rows]
            add_table(doc, templates[212], key, caption, table_numbers[key], values)
            after_table = True
        elif block.startswith("{figure:"):
            key, caption = re.fullmatch(r"\{figure:([a-z]+)\} (.+)", block).groups()
            add_figure(doc, templates[119], key, caption, figure_numbers[key])
        elif block.startswith("{math} "):
            doc.paragraphs[-1].paragraph_format.keep_with_next = True
            add_equation(doc, templates[110], block.removeprefix("{math} "))
        else:
            paragraph = prose(doc, templates[110], block, table_numbers, figure_numbers)
            paragraph.paragraph_format.first_line_indent = Pt(0)
            paragraph.paragraph_format.space_after = Pt(12)
            if chapter != 1 and after_table:
                paragraph.paragraph_format.space_before = Pt(8)
        if not block.startswith("{table:"):
            after_table = False
    doc.save(target)
    print(target)


if __name__ == "__main__":
    build_chapter(1, SOURCE, TARGET)
