# StaticScript Language Specification

**Version 0.0**

This specification is divided into six files. This file contains §1 and the table of contents.

---

## 1. Introduction

StaticScript is a statically typed systems programming language whose syntax is derived from TypeScript. A program is compiled ahead of time to machine code. Resource management is scope based: objects are destroyed deterministically at the end of their scope, and heap memory is released through explicit, compiler-checked transfer of ownership.

### 1.1 Design goals

1. The syntax shall be familiar to TypeScript programmers, and the semantics shall be those of a systems language with scope-based resource management (RAII).
2. Every allocation, dynamic dispatch, copy and unsafe operation shall be visible in the source text.
3. Programs shall be memory safe by default, using rules that can be checked locally within a single function body. The language does not use lifetime annotations.

### 1.2 Principal characteristics

- **Explicit types.** Every variable, parameter, field and return type is written in the source. A numeric literal takes its type from a suffix, from a typed context or, failing both, from a default that depends on its form (§2.1).
- **Explicit conversions.** Numeric conversions are written with `as`. The only implicit numeric conversion is lossless widening within one signedness, and the pointer-width types never convert implicitly. A small, fixed set of non-numeric implicit conversions also exists (§2.1).
- **Ownership.** Heap objects are held by a unique owner of type `own T`, which the compiler requires to be consumed exactly once (§5).
- **Static dispatch by default.** Dynamic dispatch is requested with the `dynamic` modifier (§4).
- **Typed errors.** Recoverable failures are typed values returned through the caller's frame. Programming errors are panics (§7).
- **Contained unsafety.** A fixed list of operations is available only inside `unsafe` (§6).

### 1.3 Toolchain

The compiler is `ssc`, and source files use the `.ss` extension.

```
ssc main.ss -o main
```

A crate other than the one being compiled is named with `--crate name=root.ss` (§13.2.2):

```
ssc main.ss --crate geometry=geometry/lib.ss -o main
```

The declaration `import { Vector } from "./vector"` resolves to the file `./vector.ss`.

### 1.4 Conventions of this document

- An **error** means that the program is ill-formed. A conforming implementation shall diagnose every error at compile time.
- A **panic** is a run-time failure handled as described in §7.1.
- **Undefined behavior** means that this specification imposes no requirements on the program's behavior.
- The words *shall* and *shall not* state requirements. The words *may* and *can* state permissions.
- Code examples use `ts` code blocks. A comment beginning with `error:` marks an ill-formed construct.
- Statements shown outside any function in an example are understood to appear inside a function body.
- Examples omit `import` declarations for brevity, unless the import is the subject of the example. A complete program imports every ordinary intrinsic and marker interface it uses (§12.2).
- Names are qualified by position: `::` when the left side is a type, interface or crate (`Color::Green`, `Stack<int32>::create()`), and `.` when it is a value (`stack.push(1)`). The rule is stated in §4.2.
- A reference of the form §*n* denotes a section of this specification. Section numbers are global across all files.

### 1.5 Organization

| File | Sections | Subject |
|---|---|---|
| [`01-overview.md`](01-overview.md) | §1 | Introduction and conventions |
| [`02-types.md`](02-types.md) | §2 | Primitive and composite types, literals, `string`, enumerations, variables, constants, optionals, arrays |
| [`03-declarations.md`](03-declarations.md) | §3, §4 | Functions, statements, classes, structs, interfaces, generics, iteration |
| [`04-safety-and-errors.md`](04-safety-and-errors.md) | §5, §6, §7 | Ownership and borrowing, `unsafe`, panics and exceptions |
| [`05-systems-programming.md`](05-systems-programming.md) | §8–§13 | FFI, inline assembly, concurrency, attributes, intrinsics, modules and libraries |
| [`06-examples.md`](06-examples.md) | §14 | Complete examples and examples of ill-formed programs |

### 1.6 A first program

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

The call to `write` is an import from C and therefore requires `unsafe` (§6, §8). The literal in `return 0` has no declared place, so it takes its default type, `int32`, which is the return type (§2.1).
