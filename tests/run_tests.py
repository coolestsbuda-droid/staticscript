#!/usr/bin/env python3
"""StaticScript test runner.

Test files carry a small header in their first lines:

    // test: compile-pass | compile-fail | run-pass
    // spec: §2.1                     (section(s) of docs/ that the test covers)
    // expect-exit: 0                 (run-pass only: exit code of `main`)

and, in compile-fail tests, every line on which the compiler shall report an
error is marked with a `// error: ...` comment (the convention of spec §1.4).

Modes
-----
* Without a compiler (the current situation: see ../compiler/) the runner
  performs a *structural check* of every test and every example, and reports
  the compile steps as skipped. It exits 0 when the structure is valid.
* With a compiler (`--ssc PATH`, `$SSC`, `ssc` on PATH, or
  compiler/build/ssc) it also compiles and runs the tests:
    - compile-pass: the compiler exits 0.
    - compile-fail: the compiler exits non-zero and reports errors on exactly
      the marked lines. Diagnostics are expected as `file:line[:col]: error...`.
    - run-pass:     the program compiles and exits with `expect-exit`.

Usage: python tests/run_tests.py [--ssc PATH] [--require-compiler] [-v]
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TESTS = Path(__file__).resolve().parent
ROOT = TESTS.parent
KIND_DIR = {"pass": "compile-pass", "fail": "compile-fail", "run": "run-pass"}
HEADER = re.compile(r"^//\s*(test|spec|expect-exit):\s*(.+?)\s*$")
ERROR_MARK = re.compile(r"//\s*error:")
DIAGNOSTIC = re.compile(r"^(?P<file>.+?):(?P<line>\d+)(?::\d+)?:\s*error\b")


class Test:
    def __init__(self, path):
        self.path = path
        self.lines = path.read_text(encoding="utf-8").splitlines()
        self.meta = {}
        for line in self.lines[:12]:
            m = HEADER.match(line)
            if m:
                self.meta[m.group(1)] = m.group(2)
        self.kind = self.meta.get("test")
        self.error_lines = {i + 1 for i, l in enumerate(self.lines) if ERROR_MARK.search(l)}

    @property
    def name(self):
        return str(self.path.relative_to(TESTS))


def discover():
    found = []
    for sub in KIND_DIR:
        found += [Test(p) for p in sorted((TESTS / sub).glob("*.ss"))]
    return found


def structural_problems(t):
    problems = []
    expected_kind = KIND_DIR[t.path.parent.name]
    if t.kind not in KIND_DIR.values():
        problems.append("missing or unknown `// test:` header")
    elif t.kind != expected_kind:
        problems.append(f"`test: {t.kind}` does not match directory (expected {expected_kind})")
    if "spec" not in t.meta:
        problems.append("missing `// spec:` header")
    has_main = any(re.search(r"\bfunction\s+main\s*\(", l) for l in t.lines)
    if t.kind == "compile-fail" and not t.error_lines:
        problems.append("compile-fail test has no `// error:` marker")
    if t.kind in ("compile-pass", "run-pass") and t.error_lines:
        problems.append("test that must compile contains `// error:` markers")
    if t.kind == "run-pass":
        if not re.fullmatch(r"\d+", t.meta.get("expect-exit", "")):
            problems.append("run-pass test needs a numeric `// expect-exit:` header")
        if not has_main:
            problems.append("run-pass test has no `main`")
    return problems


def find_compiler(explicit):
    for candidate in (explicit, os.environ.get("SSC"), shutil.which("ssc"),
                      str(ROOT / "compiler" / "build" / "ssc")):
        if candidate and Path(candidate).exists() or (candidate and shutil.which(candidate)):
            return candidate
    return None


def run_with_compiler(ssc, t, workdir):
    exe = Path(workdir) / (t.path.stem + (".exe" if os.name == "nt" else ""))
    proc = subprocess.run([ssc, str(t.path), "-o", str(exe)], capture_output=True, text=True)
    if t.kind == "compile-fail":
        if proc.returncode == 0:
            return "compiler accepted a program that must be rejected"
        reported = set()
        for line in (proc.stderr + proc.stdout).splitlines():
            m = DIAGNOSTIC.match(line)
            if m and Path(m.group("file")).name == t.path.name:
                reported.add(int(m.group("line")))
        missing, extra = t.error_lines - reported, reported - t.error_lines
        if missing or extra:
            return f"error lines differ: missing {sorted(missing)}, unexpected {sorted(extra)}"
        return None
    if proc.returncode != 0:
        return "compile failed:\n" + (proc.stderr or proc.stdout).strip()
    if t.kind == "run-pass":
        result = subprocess.run([str(exe)], capture_output=True, text=True)
        want = int(t.meta["expect-exit"])
        if result.returncode != want:
            return f"exit code {result.returncode}, expected {want}"
    return None


def example_files():
    return sorted((ROOT / "examples").rglob("*.ss"))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ssc", help="path to the ssc compiler")
    ap.add_argument("--require-compiler", action="store_true", help="fail if no compiler is found")
    ap.add_argument("-v", "--verbose", action="store_true")
    args = ap.parse_args()

    tests = discover()
    failures = 0

    print(f"Structural check: {len(tests)} tests")
    for t in tests:
        problems = structural_problems(t)
        if problems:
            failures += 1
            print(f"  FAIL  {t.name}")
            for p in problems:
                print(f"        - {p}")
        elif args.verbose:
            print(f"  ok    {t.name} ({t.kind}, {t.meta.get('spec')})")

    examples = example_files()
    print(f"Structural check: {len(examples)} example files")
    for e in examples:
        text = e.read_text(encoding="utf-8")
        if e.name not in ("lib.ss", "vector.ss", "shapes.ss") and not re.search(r"\bfunction\s+main\s*\(", text):
            failures += 1
            print(f"  FAIL  {e.relative_to(ROOT)}: no `main`")
        if ERROR_MARK.search(text):
            failures += 1
            print(f"  FAIL  {e.relative_to(ROOT)}: examples must not contain `// error:` markers")

    ssc = find_compiler(args.ssc)
    if ssc is None:
        print("\nCompiler: not found. The compiler is not built yet (see compiler/README.md).")
        print("Compile and run steps SKIPPED.")
        if args.require_compiler:
            return 2
    else:
        print(f"\nCompiler: {ssc}")
        with tempfile.TemporaryDirectory() as workdir:
            for t in tests:
                problem = run_with_compiler(ssc, t, workdir)
                if problem:
                    failures += 1
                    print(f"  FAIL  {t.name}: {problem}")
                elif args.verbose:
                    print(f"  ok    {t.name}")

    print("\n" + ("FAILED" if failures else "OK") + f" ({failures} problem(s))")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
