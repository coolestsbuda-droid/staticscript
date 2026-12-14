# StaticScript Language Specification: Memory Safety and Errors

**Version 0.0** · This file contains §5, §6 and §7.

---

## 5. Memory safety model

Memory safety rests on three rules. None of them requires lifetime annotations.

### Rule 1: Ownership is linear

A value of type `own T` shall be consumed **exactly once**, by one of the following:

- `delete`;
- a move into another owner (a field, a variable or an argument);
- `return`.

- An `own` value that leaves scope without being consumed is an error. Leaks, float64 release and use after move are therefore all diagnosed.
- **`?own T` is linear as well.** The compiler cannot know whether the value is `null`, so it shall be consumed on every path: `delete value` (which releases the value, or does nothing for `null`), `value ?? ...` or `value!` (which move the value out, §2.6), a move into another owner, or `return`. A `?own T` that is `null` at run time needs nothing further. Comparison with `null` moves nothing.
- An owner that releases itself at the end of its scope is obtained by wrapping the `own` value in a class that has a `destructor`. `Stack<T>` is an example.

### Rule 2: References and slices are second-class

The types `&T`, `&readonly T`, `[T]` and `readonly [T]` may be:

- parameters;
- local variables;
- return values (subject to Rule 3).

They shall not be:

- fields;
- stored on the heap;
- captured by another function;
- wrapped in `?` inside a field;
- passed to another thread.

Because a reference never outlives the frame in which it was created, a dangling reference cannot exist.

**Exclusivity** is checked locally within one function body. While a `&x` (a mutable borrow, or a view derived from it) is live, nothing else may read, write, move or `delete` `x`. While a `&readonly x` is live, nothing may write, move or `delete` `x`. This is the rule of many readers or one writer, applied without cross-function inference.

### Rule 3: Returned references name their source

A function that returns a reference or slice derives it from exactly one reference-like parameter, counting `this`. When only one candidate exists, no annotation is written:

```ts
class Stack<T: Zeroable> {
  readonly peek(): ?&readonly T { /* ... */ }      // derived from this, the only candidate
}

function longer(first: readonly [int32], second: readonly [int32]): readonly [int32] from first {
  /* two candidates: the result names its source */
}
```

The `from parameter` clause is the complete lifetime syntax. It names a parameter, and the result is treated as a borrow of that parameter. A result is never more mutable than its source: a result derived from a `&readonly` parameter, or from `this` in a `readonly` method, shall be `&readonly` or `readonly [T]`.

A slice of length zero has no source, because nothing can be read or written through it. `core::emptySlice<T>(): [T]` may be returned from anywhere. It converts to `readonly [T]` like any slice, and every index into it panics.

### Other safety guarantees

- Array and slice indexing is bounds checked and panics on failure.
- `null` exists only in `?T`. The types `*T`, `&T` and `own T` are never null. A `?T` yields its value either through an alternative (`optional ?? fallback`) or through an assertion (`optional!`, which panics on `null`). See §2.6.
- Uninitialized reads and uses after move are diagnosed.
- Data races cannot occur in safe code. Thread entry points take `own T` with `T: Send`, and mutable `static`s are inaccessible from safe code (except `#[thread_local]` ones). Shared state is reached only through the `atomic*` intrinsics, which require `unsafe`, so a safe interface for shared state is a class whose `unsafe` blocks keep the state private (§10.3).

**Consequence.** A view cannot be stored inside a struct or class. Iterator objects that hold slices and self-referential structures are therefore not expressible in safe code. Indices, `for (... of ...)` (§4.7), or `unsafe` raw pointers inside a safe wrapper are used instead.

---

## 6. `unsafe { }`

`unsafe` marks code in which the programmer carries a proof obligation. It does not disable the type checker, the move checker or the exclusivity checker. It permits a fixed list of operations that the compiler cannot prove safe. Inside an `unsafe` block, a program may:

1. Dereference a raw pointer (`*pointer`, `pointer[index]`) and perform pointer arithmetic.
2. Call `extern "C"` imports (unless declared `safe extern`), call `unsafe function`s, and call the pointer-taking intrinsics (`volatileLoad`, `volatileStore` and `atomic*` other than `atomicFence`; see §10 and §12).
3. Use `@bitCast<T>(value)` to a type that has invalid bit patterns (`bool`, enumerations, references, `own`), create a pointer from an integer (`addrToPtr`, or `@bitCast` to a raw pointer of a value that is not a non-zero constant; the opposite direction, `ptrToAddr`, is safe), or build a `string` or slice from `(data, length)` (`stringFromRaw`, `sliceFromRaw`, `readonlySliceFromRaw`).
4. Call `adopt` and `adoptArray`, which turn a raw pointer back into an `own` value. (`leak` and `leakArray` are safe, because giving up ownership cannot cause undefined behavior.)
5. Index arrays and slices without bounds checks (the block is a promise that the index is valid).
6. Read and write mutable `static`s (module-level or class-level) unless they are `#[thread_local]`, and any imported `extern "C" static` that is not `safe` (§8).
7. Use `= uninit`.
8. Write `asm` blocks (§9).

Additional rules:

- `unsafe` and `safe` are opposites. `unsafe { }` and `unsafe function` mark where the programmer carries the proof. `safe extern "C" function` marks an import for which the programmer vouches.
- `unsafe function` can be called only from `unsafe` code. The caller takes responsibility for the contract of the function.
- **Recommended practice.** Keep the block small, document the invariant, and wrap the block in a safe interface.
- Violating an invariant inside `unsafe` is undefined behavior. The compiler assumes that the programmer was correct.
- Producing a null `*T`, by pointer arithmetic, `@bitCast`, `= uninit` or an incorrect foreign signature, is such a violation.
- `unsafe` blocks can be located by searching the source, and `#![forbid(unsafe)]` rejects them throughout a crate.

```ts
function readElement(base: *int32, index: uintsize): int32 {
  unsafe { return base[index]; }          // the caller promises that index is in range
}
```

---

## 7. Errors

Two separate mechanisms report errors: panics and exceptions.

### 7.1 Panics (defects, not recoverable)

The following cause a panic: a bounds failure, division by zero, `optional!` applied to `null`, allocation failure in `new` (§4.1), `panic("message")` and `unreachable()` (both from `intrinsics`, §12.2).

- A panic calls the single `#[panic_handler] function(information: &PanicInfo): never`. `PanicInfo` is provided by `core` and carries the reason, the message and the source location.
- A panic does not unwind, and destructors do not run.
- The build mode selects abort or trap.

### 7.2 Exceptions (expected failures, recoverable)

Exceptions are **typed, declared in the function signature, and compiled to ordinary returns**. They use no unwind tables, no runtime support and **no heap**.

```ts
struct ParseError { position: uintsize; }

function parseDecimal(text: string): uint32 throws ParseError {
  if (text.length == 0) { throw ParseError { position: 0 }; }
  var value: uint32 = 0;
  var index: uintsize = 0;
  while (index < text.length) {
    let digit: char = text[index];
    if (digit < '0' || digit > '9') { throw ParseError { position: index }; }
    value = value * 10 + ((digit as uint32) - 48);
    index += 1;
  }
  return value;
}

function readPort(text: string): uint32 {
  try {
    let port: uint32 = try parseDecimal(text);
    return port;
  } catch (error: ParseError) {
    return 0U;
  }
}
```

Rules:

- **Location of the thrown object.** A thrown object is a *value* constructed in an **error slot in the caller's frame**. The caller passes a hidden pointer and the callee writes through it. The compiler reserves the slot. The expression `throw new E()` is not permitted, so there is nothing to release.
- `throws A | B` declares a closed set. The slot holds a tag and the largest member.
- Every call to a throwing function is marked `try f()`, which propagates the failure to the caller. Control flow remains visible.
- `try` applied to a call to a function that cannot throw is an error, so every `try` marks a real failure path. This includes calls that report failure with `?T`: the program writes `core::convert<float32>(value) ?? 0.0F` and not `try core::convert<float32>(value)`.
- The signature, and not the function name, states how a function fails: `throws E` when the caller needs the reason (`parseDecimal`), and `?T` when success or failure is sufficient (`convert`, `Utf8::decodeAt`).
- A block `try { } catch (error: E) { }` catches the `try`-marked calls inside it. The `catch` list is checked against the `throws` set, and uncaught types shall belong to the `throws` set of the enclosing function.
- Throwing is a normal return path, so **destructors of every live local run** on the way out, in reverse order.
- A thrown value that has a destructor is destroyed at the end of its `catch`, or moved onward by a propagating `try`.
- `extern "C"` functions cannot throw, so they handle every failure internally.
- Cost: one flag test after each throwing call. No table lookup and no allocation occur.
