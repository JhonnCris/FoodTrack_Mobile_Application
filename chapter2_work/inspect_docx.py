from docx import Document
from pathlib import Path
import sys

path = Path(sys.argv[1])
doc = Document(path)
print(f"sections={len(doc.sections)} paragraphs={len(doc.paragraphs)} tables={len(doc.tables)}")
for i, sec in enumerate(doc.sections, 1):
    print(f"SECTION {i}: page={sec.page_width.inches:.2f}x{sec.page_height.inches:.2f} margins={sec.left_margin.inches:.2f},{sec.right_margin.inches:.2f},{sec.top_margin.inches:.2f},{sec.bottom_margin.inches:.2f}")
for i, p in enumerate(doc.paragraphs, 1):
    text = p.text.replace('\n', ' | ')
    if text:
        print(f"P{i} [{p.style.name}] {text}")
for ti, table in enumerate(doc.tables, 1):
    print(f"TABLE {ti}: {len(table.rows)}x{len(table.columns)}")
    for ri, row in enumerate(table.rows, 1):
        print(f"  R{ri}: " + ' || '.join(cell.text.replace('\n', ' | ') for cell in row.cells))
