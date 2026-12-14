# Contributing

StaticScript is at the specification stage (version 0.0). The most useful
contributions right now are:

- **Specification fixes**: ambiguities, contradictions, typos in `docs/`.
- **Examples** in `examples/`.
- **Tests** in `tests/`.

The compiler is under maintenance and not built yet (see
[`compiler/README.md`](compiler/README.md)), so nothing can be compiled today.

## Specification changes

- Section numbers (§) are global across the five files in `docs/`. Keep them
  stable, and update cross-references when a section moves.
- Use *shall* / *shall not* for requirements and *may* / *can* for permissions
  (spec §1.4). Code blocks use `ts`, and an ill-formed construct is marked with
  a `// error:` comment.
- Run `python scripts/check_links.py` before opening a pull request.

## Adding a test

Put the file in the directory that matches its kind, and start it with the
header the runner expects:

```ts
// test: compile-pass        // or compile-fail, or run-pass
// spec: §2.1                // the section(s) it covers
// expect-exit: 0            // run-pass only
```

| Directory | Kind | Rule |
|---|---|---|
| `tests/pass/` | `compile-pass` | Compiles. No `// error:` markers. |
| `tests/fail/` | `compile-fail` | Every line the compiler shall reject carries `// error: reason`. Every other line is valid. |
| `tests/run/`  | `run-pass` | Has a `main` that returns `expect-exit`. |

Tests should be self-contained: declare the helper types they use, so the only
diagnostics are the marked ones. Then run `python tests/run_tests.py`.

## Adding an example

Add a `.ss` file to `examples/`, tie it to a spec section in its header
comment, and give it a `main` that returns `0` on success. List it in
`examples/README.md`. Examples must be well-formed: ill-formed programs belong
in `tests/fail/`.
