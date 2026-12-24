"""Build docs/User_Manual.pdf (requires the free reportlab package)."""
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import CondPageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

OUTPUT = Path(__file__).resolve().parent.parent / "docs" / "User_Manual.pdf"
STYLES = getSampleStyleSheet()


def heading(text):
    return Paragraph(text, STYLES["Heading2"])


def text(content):
    return Paragraph(content, STYLES["BodyText"])


def code(content):
    style = STYLES["Code"].clone("Block", leftIndent=0, backColor=colors.whitesmoke, borderPadding=5,
                                 spaceBefore=6, spaceAfter=8)
    return Preformatted(content, style)


def steps(items):
    return [text(f"{number}. {item}") for number, item in enumerate(items, 1)]


def table(rows, widths):
    cells = [[text(cell) for cell in row] for row in rows]
    result = Table(cells, colWidths=widths, repeatRows=1, hAlign="LEFT")
    result.setStyle(TableStyle([
        ("GRID", (0, 0), (-1, -1), 0.5, colors.grey),
        ("BACKGROUND", (0, 0), (-1, 0), colors.lightgrey),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
    ]))
    return result


def footer(canvas, document):
    canvas.setFont("Helvetica", 9)
    canvas.drawCentredString(A4[0] / 2, 30, f"Driver Backup and Restore - page {document.page}")


def build():
    OUTPUT.parent.mkdir(exist_ok=True)
    story = [
        Paragraph("Driver Backup and Restore", STYLES["Title"]),
        text("User manual - version 1.0.0 - Windows 10"),
        heading("1. Overview"),
        text("The tool saves the third-party device drivers installed on the computer and reinstalls them "
             "later, for example after a clean installation of Windows. It uses DISM and PnPUtil, both "
             "included in Windows. Drivers shipped with Windows are not exported."),
        heading("2. Requirements and installation"),
        *steps([
            "Use Windows 10 version 1607 or later with an administrator account.",
            "Download the ZIP, open its Properties, tick Unblock, then extract it.",
            "Keep DriverBackupRestore.bat and DriverBackupRestore.ps1 in the same folder.",
        ]),
        heading("3. Back up drivers"),
        *steps([
            "Run DriverBackupRestore.bat and accept the UAC prompt.",
            "Type 1 and press Enter.",
            "Select the destination, preferably on an external drive.",
            "Wait for the message 'Backup completed'.",
        ]),
        text("A new folder named Drivers_COMPUTER_date_time is created. It contains:"),
        table([
            ["Item", "Content"],
            ["Driver subfolders", "INF, catalog and binary files of each package"],
            ["drivers.csv", "Provider, class, version and date of each driver"],
            ["backup-info.json", "Source computer, Windows version and architecture"],
            ["backup.log", "Output of the backup operation"],
        ], [130, 320]),
        heading("4. Restore drivers"),
        *steps([
            "Save your work and run DriverBackupRestore.bat.",
            "Type 2 and select the Drivers_... folder.",
            "Read the backup information and the warnings, then type y to continue.",
            "Restart the computer when the operation ends.",
        ]),
        text("The restore stops if the processor architecture differs. Restore on the same computer model "
             "whenever possible. A restore point is attempted first: it requires System Protection to be "
             "enabled, and Windows may skip it if another one was created recently."),
        heading("5. Manual restore with Device Manager"),
        *steps([
            "Choose menu option 3.",
            "Right-click the device and select Update driver.",
            "Select Browse my computer for driver software.",
            "Choose the backup folder, keep Include subfolders ticked and click Next.",
        ]),
        CondPageBreak(120),
        heading("6. Command line"),
        code('DriverBackupRestore.bat -Action Backup -Path "E:\\DriverBackups" -NoPause\n'
             'DriverBackupRestore.bat -Action Restore -Path "E:\\Drivers_PC_date" -NoPause'),
        text("-NoPause disables every prompt, including the restore confirmation, and never restarts "
             "the computer. It requires -Action and, for Backup and Restore, -Path."),
        Spacer(1, 6),
        table([
            ["Exit code", "Meaning"],
            ["0", "Success"],
            ["1", "Error"],
            ["2", "Cancelled by the user"],
            ["3010", "Success, reboot required"],
        ], [80, 370]),
        heading("7. Troubleshooting"),
        table([
            ["Problem", "Solution"],
            ["Mapped network drive is missing", "Elevated processes may not see mapped drives. Use a UNC path."],
            ["DISM fails", "Check free space and write access, then read backup.log."],
            ["PnPUtil fails", "Read the log in %ProgramData%\\DriverBackupRestore\\Logs."],
            ["Script is blocked", "Unblock the ZIP. Group Policy of a managed PC may still block scripts."],
            ["Drive root as -Path fails", "Do not quote a root with one trailing backslash: use -Path E:\\ without quotes."],
        ], [160, 290]),
        heading("8. Credits"),
        text("Inspired by the batch script by Matthew Wai published on TenForums. Released under the MIT License."),
    ]
    SimpleDocTemplate(str(OUTPUT), pagesize=A4, title="Driver Backup and Restore - User Manual",
                      author="Furio").build(story, onFirstPage=footer, onLaterPages=footer)


if __name__ == "__main__":
    build()
