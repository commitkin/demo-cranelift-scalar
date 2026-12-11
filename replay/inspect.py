"""Check LLVM's read-only report for the single exported scalar."""
import re
import subprocess
import sys
from pathlib import Path

host = re.search(r"^host: (.+)$", subprocess.check_output(["rustc", "-vV"], text=True), re.M)[1]
sysroot = Path(subprocess.check_output(["rustc", "--print", "sysroot"], text=True).strip())
reader = sysroot / "lib" / "rustlib" / host / "bin" / "llvm-readobj"
report = subprocess.check_output([reader, "--file-headers", "--sections", "--section-data", "--symbols", sys.argv[1]], text=True)
assert "Format: Mach-O arm64" in report
assert re.search(r"FileType: Relocatable", report)
sections = re.findall(r"  Section \{\n(.*?)\n  \}", report, re.S)
section, = sections
assert re.search(r"Name: __const\b", section) and re.search(r"Segment: __TEXT\b", section), section
assert re.search(r"Size: 0x4\b", section) and re.search(r"0000: 78563412\b", section), section
symbol, = re.findall(r"  Symbol \{\n(.*?)\n  \}", report, re.S)
assert re.search(r"Name: _answer\b", symbol) and re.search(r"^\s*Extern\s*$", symbol, re.M), symbol
kind = re.search(r"^\s*Type: (.+)$", symbol, re.M)[1]
section_ref = re.search(r"^\s*Section: (.+)$", symbol, re.M)[1]
value = re.search(r"^\s*Value: (.+)$", symbol, re.M)[1]
summary = f"_answer type={kind}, symbol section={section_ref}, value={value}; __TEXT,__const bytes=78 56 34 12"
if kind != "Section (0xE)" or section_ref != "__const (0x1)" or int(value, 16) != int(re.search(r"Address: (0x[0-9A-Fa-f]+)", section)[1], 16):
    sys.exit(f"Expected a defined external section symbol for the integer 0x12345678. LLVM reported {summary}")
print(summary)

