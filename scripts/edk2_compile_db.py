#!/usr/bin/env python3
"""Generate compile_commands.json for the EDK2 (OVMF) tree.

The EDK2 build system (BaseTools) does not emit a compile database. It does,
however, generate one GNUmakefile per module under Build/<Platform>/<TOOLCHAIN>
containing the exact compile command for every C source of that module:

    CC_FLAGS = ...
    INC = -I... -I...
    "$(CC)" $(DEPS_FLAGS) $(CC_FLAGS) -c -o <obj> $(INC) <src.c>

This script walks those makefiles, expands the variables, and emits a
compile_commands.json at the EDK2 workspace root for clangd.

Usage:
    python scripts/edk2_compile_db.py [edk2_root]

    edk2_root defaults to src/edk2-stable202605 relative to the repo root.
    Re-run after rebuilding OVMF.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_EDK2 = REPO_ROOT / "src" / "edk2-stable202605"

# Line continuation -> single line (make semantics) so multi-line INC etc. parse.
CONT_RE = re.compile(r"\\\n")
VAR_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$", re.M)
RULE_RE = re.compile(
    r'^\t"\$\(CC\)" \$\(DEPS_FLAGS\) \$\(CC_FLAGS\) -c -o (\S+) \$\(INC\) (\S+)$',
    re.M,
)


def parse_vars(text: str) -> dict[str, str]:
    return {m.group(1): m.group(2).strip() for m in VAR_RE.finditer(text)}


def expand(s: str, variables: dict[str, str]) -> str:
    """Iteratively expand $(VAR) references until fixpoint."""
    for _ in range(10):
        new = re.sub(r"\$\(([A-Za-z_][A-Za-z0-9_]*)\)",
                     lambda m: variables.get(m.group(1), m.group(0)), s)
        if new == s:
            break
        s = new
    return s


def convert(edk2_root: Path) -> int:
    # Modules live at varying depth under Build/<Platform>/<Toolchain>/<Arch>/...
    build_dir = edk2_root / "Build"
    makefiles = sorted(build_dir.rglob("GNUmakefile"))
    entries = []
    for mk in makefiles:
        raw = mk.read_text(errors="replace")
        text = CONT_RE.sub(" ", raw)
        variables = parse_vars(text)
        # WORKSPACE is an environment variable during the real build, not a
        # makefile variable; supply it so $(WORKSPACE)/... paths expand.
        variables.setdefault("WORKSPACE", str(edk2_root))
        cc_flags = expand(variables.get("CC_FLAGS", ""), variables)
        inc = expand(variables.get("INC", ""), variables)
        debug_dir = expand(variables.get("DEBUG_DIR", ""), variables)
        module_dir = mk.parent
        # -include AutoGen.h resolves via -I$(DEBUG_DIR) under make; make it
        # absolute so clangd cannot miss it.
        cc_flags = cc_flags.replace(
            "-include AutoGen.h", f"-include {debug_dir}/AutoGen.h"
        )
        for m in RULE_RE.finditer(text):
            obj, src = m.group(1), m.group(2)
            obj = expand(obj, variables)
            src = expand(src, variables)
            if not src.endswith(".c"):
                continue
            src_path = Path(src)
            if not src_path.is_absolute():
                src_path = (module_dir / src).resolve()
            if not src_path.exists():
                print(f"warning: missing source {src_path}", file=sys.stderr)
                continue
            if "$(WORKSPACE)" in inc or "$(WORKSPACE)" in cc_flags:
                print(f"warning: unexpanded $(WORKSPACE) in {mk.parent.name}",
                      file=sys.stderr)
            cmd = f"gcc {cc_flags} -c -o {obj} {inc} {src_path}"
            entries.append(
                {
                    "directory": str(module_dir),
                    "file": str(src_path),
                    "command": cmd,
                }
            )

    out = edk2_root / "compile_commands.json"
    out.write_text(json.dumps(entries, indent=1))
    print(f"{len(entries)} entries from {len(makefiles)} module makefiles -> {out}")
    return 0


def main() -> int:
    edk2_root = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_EDK2
    if not (edk2_root / "Build").is_dir():
        print(f"error: {edk2_root} has no Build/ tree; build OVMF first", file=sys.stderr)
        return 1
    return convert(edk2_root)


if __name__ == "__main__":
    raise SystemExit(main())
