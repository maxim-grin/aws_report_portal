"""
Renders a report document (report + embedded line items) into a PDF.
"""

import io

from reportlab.lib.pagesizes import letter
from reportlab.lib.units import inch
from reportlab.pdfgen import canvas


def build_report_pdf(report: dict) -> bytes:
    buffer = io.BytesIO()
    c = canvas.Canvas(buffer, pagesize=letter)
    width, height = letter

    y = height - 1 * inch
    c.setFont("Helvetica-Bold", 16)
    c.drawString(1 * inch, y, "Paystub")
    y -= 0.35 * inch

    c.setFont("Helvetica", 10)
    c.drawString(1 * inch, y, f"Period: {report.get('period_start')} — {report.get('period_end')}")
    y -= 0.4 * inch

    c.setFont("Helvetica-Bold", 11)
    c.drawString(1 * inch, y, "Description")
    c.drawString(5 * inch, y, "Amount")
    y -= 0.05 * inch
    c.line(1 * inch, y, width - 1 * inch, y)
    y -= 0.25 * inch

    c.setFont("Helvetica", 10)
    for item in report.get("line_items", []):
        c.drawString(1 * inch, y, str(item.get("description", "")))
        c.drawRightString(width - 1 * inch, y, f"${item.get('amount', 0):,.2f}")
        y -= 0.25 * inch

    y -= 0.15 * inch
    c.line(1 * inch, y, width - 1 * inch, y)
    y -= 0.3 * inch

    c.setFont("Helvetica-Bold", 11)
    c.drawString(1 * inch, y, "Gross total")
    c.drawRightString(width - 1 * inch, y, f"${report.get('gross_total', 0):,.2f}")

    c.showPage()
    c.save()

    buffer.seek(0)
    return buffer.read()
