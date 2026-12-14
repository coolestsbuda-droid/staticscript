# StaticScript Examples

These programs illustrate the language specification (§1-§13). They are
written from the specification and have not been compiled yet.

| Example | Specification | Description |
|---|---|---|
| [`hello_world.ss`](hello_world.ss) | §1.6 | A minimal C `write` call |
| [`generic_container.ss`](generic_container.ss) | §4.5 | A generic pair container |
| [`text_bytes.ss`](text_bytes.ss) | §2.3 | Text as byte-oriented strings |
| [`c_interop.ss`](c_interop.ss) | §8 | C handles and opaque types |
| [`atomics.ss`](atomics.ss) | §10, §12 | Atomic state behind a safe interface |
| [`conditional_compilation.ss`](conditional_compilation.ss) | §11.1 | Target-specific declarations |
| [`error_handling.ss`](error_handling.ss) | §7.2 | Typed `throws` and `catch` |
| [`structs_generics.ss`](structs_generics.ss) | §4.3-§4.5 | Structs, methods and generic functions |
| [`arrays.ss`](arrays.ss) | §2.7 | Fixed arrays and iteration |
| [`multifile/`](multifile/) | §13.2 | A small, two-file crate |

