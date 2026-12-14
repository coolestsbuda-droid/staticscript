# StaticScript

A statically typed **systems programming language** with TypeScript-derived
syntax, compiled ahead of time to machine code, with scope-based resource
management and compiler-checked memory safety, and **no lifetime annotations**.

> ## ⚠️ Project status: specification only
>
> **The compiler (`ssc`) is under maintenance and has not been built yet.**
> This repository currently contains the language specification (version 0.0),
> example programs and a conformance test suite. Nothing here can be compiled
> or run today. See [`compiler/`](compiler/).

```ts
extern "C" function write(fileDescriptor: int32, buffer: *char, count: uintsize): intsize;

const STANDARD_OUTPUT: int32 = 1;

function main(): int32 {
  let message: string = "Hello, StaticScript\n";
  unsafe {
    let written: intsize = write(STANDARD_OUTPUT, message.data, message.length);
  }
  return 0;
}
```

## Design in brief

- **Familiar syntax, systems semantics.** TypeScript-like syntax with RAII,
  explicit allocation and no garbage collector or runtime.
- **Explicit everything.** Every type is written. Numeric conversions use `as`
  (the only implicit one is lossless widening within one signedness). Every
  allocation, dynamic dispatch (`dynamic`), copy and unsafe operation is
  visible in the source.
- **Ownership without lifetimes.** Heap values have a unique owner `own T` that
  must be consumed exactly once. References (`&T`, `&readonly T`) and slices
  are second-class, so safety is checked inside a single function body.
- **Typed errors.** Recoverable failures are `throws` values returned through
  the caller's frame (no unwinding, no heap). Programming errors are panics.
- **Contained unsafety.** A fixed list of operations needs `unsafe { }`, and
  `#![forbid(unsafe)]` rejects it crate-wide.
- **Systems features built in.** C FFI, inline assembly, atomic and volatile
  access, `#[cfg]` conditional compilation, `no_std` support.

## Repository layout

```
staticscript/
├── README.md
├── LICENSE
├── CHANGELOG.md
├── CONTRIBUTING.md
├── docs/                 Language specification, version 0.0 (6 files)
├── examples/             Example programs (10)
├── tests/                Conformance tests + runner (18 tests)
├── compiler/             Placeholder: compiler not built yet
├── scripts/              Repository tooling (Markdown link checker)
└── .github/              CI workflow, issue and pull request templates
```

## Documentation

Start with the overview, then read in order. Section numbers (§) are global
across all files. See [`docs/README.md`](docs/README.md) for an index.

| File | Sections | Subject |
|---|---|---|
| [`01-overview.md`](docs/01-overview.md) | §1 | Introduction, goals, conventions |
| [`02-types.md`](docs/02-types.md) | §2 | Primitive and composite types, literals, `string`, enums, variables, optionals, arrays |
| [`03-declarations.md`](docs/03-declarations.md) | §3, §4 | Functions, statements, classes, structs, interfaces, generics, iteration |
| [`04-safety-and-errors.md`](docs/04-safety-and-errors.md) | §5, §6, §7 | Ownership and borrowing, `unsafe`, panics and exceptions |
| [`05-systems-programming.md`](docs/05-systems-programming.md) | §8–§13 | FFI, inline assembly, concurrency, attributes, intrinsics, modules |
| [`06-examples.md`](docs/06-examples.md) | §14 | Complete examples and ill-formed programs |

## Examples

Ten programs in [`examples/`](examples/), each tied to the section of the
specification it illustrates: hello world, a generic container, text as bytes,
C interop with an opaque type, atomics, `#[cfg]`, error handling, structs and
generics, arrays, and a multi-file crate. See
[`examples/README.md`](examples/README.md).

They are written from the specification and **have not been compiled**.

## Tests

[`tests/`](tests/) holds 18 conformance tests in three groups: programs that
must compile (`pass/`), programs that must be rejected, with every expected
diagnostic marked inline (`fail/`), and programs that must exit with a given
code (`run/`).

```
python tests/run_tests.py          # structural check now; compiles and runs once ssc exists
python scripts/check_links.py      # verify relative links in all Markdown files
```

Until the compiler exists, the runner validates the structure of every test and
example and reports the compile and run steps as skipped. See
[`tests/README.md`](tests/README.md).

## Toolchain (planned)

The compiler will be `ssc`, and source files use the `.ss` extension
(spec §1.3):

```
ssc main.ss -o main
ssc main.ss --crate geometry=geometry/lib.ss -o main
```

## Contributing

Specification fixes, new examples and new tests are welcome. See
[`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

[MIT](LICENSE)

