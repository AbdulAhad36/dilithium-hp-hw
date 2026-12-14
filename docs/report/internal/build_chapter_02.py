"""Create the Chapter 2 review copy and its reproducible operation diagram."""

from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageDraw, ImageFont
from reportlab.pdfgen import canvas

from build_chapter_01 import build_chapter

ROOT = Path(__file__).resolve().parent
FLOWS = {
    "Key generation": (
        "Random bytes and\nsecurity level",
        "Generate the matrix\nand two secret vectors",
        "Round the result and\nkeep the remainder",
        "Store the key pair",
    ),
    "Signing": (
        "Signing key, message\nand randomness",
        "Hash the message with\nthe public key digest",
        "Calculate a response.\nRetry if a check fails",
        "Return the signature",
    ),
    "Verification": (
        "Public key, message\nand signature",
        "Check the format and\nrecreate the challenge",
        "Apply hints and\ncheck the digest",
        "Accept or reject",
    ),
}
WIDTH, HEIGHT = 720, 306
BOX_WIDTH, BOX_HEIGHT = 220, 47
FIRST_ROW, ROW_PITCH = 33, 72


def draw_operations(folder):
    folder.mkdir(exist_ok=True)
    base = folder / "operations"
    scale = 3
    image = Image.new("RGB", (scale * WIDTH, scale * HEIGHT), "white")
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype("C:/Windows/Fonts/times.ttf", 17 * scale)
    bold = ImageFont.truetype("C:/Windows/Fonts/timesbd.ttf", 18 * scale)
    svg = ET.Element("svg", xmlns="http://www.w3.org/2000/svg", viewBox=f"0 0 {WIDTH} {HEIGHT}")
    pdf = canvas.Canvas(str(base.with_suffix(".pdf")), pagesize=(WIDTH, HEIGHT))
    file = ET.Element("mxfile")
    page = ET.SubElement(file, "diagram", name="ML-DSA operations")
    model = ET.SubElement(page, "mxGraphModel", pageWidth=str(WIDTH), pageHeight=str(HEIGHT))
    graph = ET.SubElement(model, "root")
    ET.SubElement(graph, "mxCell", id="0")
    ET.SubElement(graph, "mxCell", id="1", parent="0")

    def text(x, y, content, heading=False):
        size = 18 if heading else 17
        node = ET.SubElement(svg, "text", {
            "x": str(x), "y": str(y), "text-anchor": "middle",
            "font-family": "Times New Roman, serif", "font-size": str(size),
        })
        if heading:
            node.set("font-weight", "bold")
        node.text = content
        pdf.setFont("Times-Bold" if heading else "Times-Roman", size)
        pdf.drawCentredString(x, HEIGHT - y, content)
        draw.text((scale * x, scale * y), content, font=bold if heading else font,
                  anchor="ms", fill="black")

    def vertex(identity, value, style, x, y, width, height):
        cell = ET.SubElement(graph, "mxCell", id=identity, parent="1", vertex="1",
                             value=value, style=style)
        ET.SubElement(cell, "mxGeometry", x=str(x), y=str(y), width=str(width),
                      height=str(height), attrib={"as": "geometry"})

    for column, (heading, blocks) in enumerate(FLOWS.items()):
        left = 10 + 240 * column
        mid = left + BOX_WIDTH // 2
        text(mid, 21, heading, True)
        vertex(f"title{column}", heading, "text;fontFamily=Times New Roman;fontSize=18;fontStyle=1;align=center;",
               left, 2, BOX_WIDTH, 23)
        for row, block in enumerate(blocks):
            top = FIRST_ROW + ROW_PITCH * row
            identity = f"block{column}_{row}"
            ET.SubElement(svg, "rect", x=str(left), y=str(top), width=str(BOX_WIDTH),
                          height=str(BOX_HEIGHT), fill="white", stroke="black")
            pdf.rect(left, HEIGHT - top - BOX_HEIGHT, BOX_WIDTH, BOX_HEIGHT)
            draw.rectangle((scale * left, scale * top, scale * (left + BOX_WIDTH),
                            scale * (top + BOX_HEIGHT)), outline="black", width=scale)
            vertex(identity, block, "whiteSpace=wrap;align=center;fontFamily=Times New Roman;fontSize=17;",
                   left, top, BOX_WIDTH, BOX_HEIGHT)
            lines = block.splitlines()
            for index, line in enumerate(lines):
                text(mid, top + (29 if len(lines) == 1 else 19 + 19 * index), line)
            if row + 1 == len(blocks):
                continue
            start = top + BOX_HEIGHT
            end = top + ROW_PITCH - 3
            ET.SubElement(svg, "path", d=f"M {mid} {start} V {end} m -5 -6 l 5 6 5 -6",
                          fill="none", stroke="black")
            pdf.line(mid, HEIGHT - start, mid, HEIGHT - end)
            pdf.lines([(mid - 5, HEIGHT - end + 6, mid, HEIGHT - end),
                       (mid, HEIGHT - end, mid + 5, HEIGHT - end + 6)])
            draw.line([(mid * scale, start * scale), (mid * scale, end * scale)],
                      fill="black", width=scale)
            draw.line([((mid - 5) * scale, (end - 6) * scale), (mid * scale, end * scale),
                       ((mid + 5) * scale, (end - 6) * scale)], fill="black", width=scale)
            edge = ET.SubElement(graph, "mxCell", id=f"edge{column}_{row}", edge="1", parent="1",
                                 source=identity, target=f"block{column}_{row + 1}", style="endArrow=open;")
            ET.SubElement(edge, "mxGeometry", relative="1", attrib={"as": "geometry"})
    image.save(base.with_suffix(".png"), dpi=(360, 360))
    ET.ElementTree(svg).write(base.with_suffix(".svg"), encoding="utf-8", xml_declaration=True)
    ET.ElementTree(file).write(base.with_suffix(".drawio"), encoding="utf-8", xml_declaration=True)
    pdf.save()


if __name__ == "__main__":
    draw_operations(ROOT / "figures")
    build_chapter(2, ROOT / "CHAPTER_02.md", ROOT.parent / "output" / "Thesis_Chapter_02.docx")
