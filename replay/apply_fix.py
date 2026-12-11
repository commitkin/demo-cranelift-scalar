"""Port only the movement from Wasmtime #14519 to the pre-newtype source."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
src = root / "src/backend.rs"
code = src.read_text()
start = code.index("        if used {")
end = code.index("        let align =", start)
block = code[start:end]
assert block.count("self.object.symbol_flags_mut(symbol)") == 1
assert block.count("N_NO_DEAD_STRIP") == 1
code = code[:start] + code[end:]
after = code.index("        Ok(())", code.index(".add_symbol_bss(symbol, section"))
src.write_text(code[:after] + "\n" + block.rstrip() + "\n" + code[after:])

