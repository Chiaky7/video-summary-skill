#!/usr/bin/env python3
"""Convert a Markdown file to a .docx using only the Python standard library.

Supports a subset of Markdown: # / ## / ### headings, "- " bullets, **bold**.
No external dependencies (no python-docx, no Word, no pandoc).

Usage:
    python md2docx.py <input.md> <output.docx>
"""

import argparse
import os
import re
import zipfile

NS = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"


def esc(s):
    return (s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
             .replace('"', "&quot;").replace("'", "&apos;"))


def make_run(text, size, bold):
    if not text:
        return ""
    rpr = '<w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="宋体"/>'
    if bold:
        rpr += "<w:b/>"
    rpr += f'<w:sz w:val="{size}"/><w:szCs w:val="{size}"/></w:rPr>'
    return f'<w:r>{rpr}<w:t xml:space="preserve">{esc(text)}</w:t></w:r>'


def make_paragraph(text, size, bold=False, bullet=False, heading=False):
    ppr = ('<w:pPr><w:spacing w:before="240" w:after="120"/></w:pPr>'
           if heading else '<w:pPr><w:spacing w:after="120"/></w:pPr>')
    runs = make_run("•  ", size, True) if bullet else ""
    for i, part in enumerate(re.split(r"\*\*", text)):
        runs += make_run(part, size, bold or (i % 2 == 1))
    return f"<w:p>{ppr}{runs}</w:p>"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("markdown", help="input Markdown file")
    parser.add_argument("out_docx", help="output .docx file")
    args = parser.parse_args()

    with open(args.markdown, encoding="utf-8") as f:
        lines = f.read().splitlines()

    body = ""
    for line in lines:
        m = re.match(r"^(#{1,3})\s+(.*)", line)
        if m:
            size = {1: 32, 2: 28, 3: 24}[len(m.group(1))]
            body += make_paragraph(m.group(2), size, bold=True, heading=True)
        elif line.startswith("- "):
            body += make_paragraph(line[2:], 22, bullet=True)
        elif line.strip() == "":
            continue
        else:
            body += make_paragraph(line, 22)

    document = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        f'<w:document xmlns:w="{NS}"><w:body>{body}'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>'
        '</w:sectPr></w:body></w:document>'
    )
    content_types = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>'
    )
    rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="word/document.xml"/></Relationships>'
    )

    if os.path.exists(args.out_docx):
        os.remove(args.out_docx)
    with zipfile.ZipFile(args.out_docx, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("[Content_Types].xml", content_types)
        z.writestr("_rels/.rels", rels)
        z.writestr("word/document.xml", document)

    print(f"created: {args.out_docx} ({os.path.getsize(args.out_docx)} bytes)")


if __name__ == "__main__":
    main()
