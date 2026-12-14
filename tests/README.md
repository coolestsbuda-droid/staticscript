# Tests

Conformance tests for the language specification in [`../docs/`](../docs/).

> The compiler is not built yet (see [`../compiler/`](../compiler/)). Until it
> exists, `run_tests.py` checks the *structure* of the tests and reports the
> compile and run steps as skipped.

```
python tests/run_tests.py            # all tests
python tests/run_tests.py -v         # list every test
python tests/run_tests.py --ssc PATH # use a specific compiler
python tests/run_tests.py --require-compiler   # fail if no compiler is found
```

## Layout

| Directory | Kind | Expectation |
|---|---|---|
| [`pass/`](pass/) | `compile-pass` | The program compiles. |
| [`fail/`](fail/) | `compile-fail` | The compiler rejects it, with errors on exactly the lines marked `// error:`. |
| [`run/`](run/) | `run-pass` | The program compiles, and `main` returns `expect-exit`. |

| Test | Covers |
|---|---|
| `pass/literal_typing.ss` | §2.1 literal typing |
| `pass/overload_resolution.ss` | §3 overloads, function pointers |
| `pass/structs_and_implement.ss` | §4.3, §4.4 structs, `implement` |
| `pass/interfaces_dispatch.ss` | §4 static and `dynamic` dispatch |
| `pass/ownership_raii.ss` | §4.1, §5 `own`, `delete`, destructors |
| `pass/throws_and_try.ss` | §7.2 `throws`, `try`, `catch` |
| `fail/numeric_conversions.ss` | §2.1 conversions and literal fitting |
| `fail/text_and_chars.ss` | §2.1, §2.3 `char` and `string` |
| `fail/ownership_and_borrowing.ss` | §5 linearity, exclusivity, references |
| `fail/optionals_and_opaque.ss` | §2.6, §4.6 `?T`, `opaque` |
| `fail/arrays.ss` | §2.7 arrays |
| `fail/declarations.ss` | §2.5, §3.1, §4.4 statics, constants, structs, statements |
| `fail/builtin_interfaces.ss` | §4.8 built-in interfaces |
| `fail/intrinsics.ss` | §12 intrinsic calls |
| `fail/intrinsic_imports.ss` | §12.2 intrinsic imports |
| `run/integer_wrapping.ss` | §2.1 wrapping, `as`, saturation |
| `run/string_bytes.ss` | §2.3 strings as bytes, `Utf8` |
| `run/optional_defaults.ss` | §2.6 `??` |

## File format

Each test starts with a header:

```ts
// test: compile-fail
// spec: §2.1
// expect-exit: 0        (run-pass only)
```

In `compile-fail` tests, a line carrying `// error: reason` is a line on which
the compiler shall report an error, and every other line shall be valid. This
is the convention of spec §1.4. Diagnostics are expected in the form
`file.ss:LINE[:COL]: error: message`.

To add a test, see [`../CONTRIBUTING.md`](../CONTRIBUTING.md).
