# Compiler

## 🚧 Under maintenance: not built yet

The StaticScript compiler, `ssc`, **has not been built yet**. This directory is
intentionally empty apart from this file. Nothing in this repository can be
compiled or run until the compiler exists.

## What it will be

From the specification (§1.3):

- The compiler is named `ssc`. Source files use the `.ss` extension.
- It compiles ahead of time to machine code.
- Basic use: `ssc main.ss -o main`.
- A crate other than the one being compiled is named with
  `--crate name=root.ss`: `ssc main.ss --crate geometry=geometry/lib.ss -o main`.

The specification in [`../docs/`](../docs/) defines the language it shall
implement. A conforming implementation shall diagnose every *error*
(ill-formed program) at compile time (§1.4).

## How tests will use it

[`../tests/run_tests.py`](../tests/run_tests.py) already knows how to drive a
compiler. It looks for `ssc` in this order: `--ssc PATH`, the `SSC` environment
variable, `ssc` on `PATH`, then `compiler/build/ssc`. For `compile-fail` tests
it expects diagnostics of the form

```
file.ss:LINE[:COL]: error: message
```

on exactly the lines marked `// error:` in the test. See
[`../tests/README.md`](../tests/README.md).
