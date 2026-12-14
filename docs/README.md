# StaticScript Language Specification

**Version 0.0.** The specification is split into five files. Section numbers (§)
are global across all files.

| File | Sections | Subject |
|---|---|---|
| [`01-overview.md`](01-overview.md) | §1 | Introduction, design goals, conventions, a first program |
| [`02-types.md`](02-types.md) | §2 | Primitive types, conversions, literals, `string`, enumerations, variables, optionals, arrays |
| [`03-declarations.md`](03-declarations.md) | §3, §4 | Functions, statements, classes, structs, interfaces, generics, iteration |
| [`04-safety-and-errors.md`](04-safety-and-errors.md) | §5, §6, §7 | Ownership and borrowing, `unsafe`, panics and exceptions |
| [`05-systems-programming.md`](05-systems-programming.md) | §8–§13 | FFI, inline assembly, concurrency, attributes, intrinsics, libraries and modules |

## Where to look

| I want to know about... | Read |
|---|---|
| Integer types, `as`, literal suffixes | §2.1 in `02-types.md` |
| `string` and `char` | §2.1, §2.3 in `02-types.md` |
| Optionals (`?T`, `??`, `!`) | §2.6 in `02-types.md` |
| Arrays and slices | §2.7 in `02-types.md` |
| Classes, structs, `implement` | §4 in `03-declarations.md` |
| `own`, borrowing, exclusivity | §5 in `04-safety-and-errors.md` |
| `unsafe` | §6 in `04-safety-and-errors.md` |
| `throws` and panics | §7 in `04-safety-and-errors.md` |
| C interop | §8 in `05-systems-programming.md` |
| Atomics and volatile | §10, §12 in `05-systems-programming.md` |
| Modules and crates | §13 in `05-systems-programming.md` |

Runnable-looking programs derived from this specification are in
[`../examples/`](../examples/), and conformance tests are in
[`../tests/`](../tests/).
