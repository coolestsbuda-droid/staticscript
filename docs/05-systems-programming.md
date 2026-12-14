# StaticScript Language Specification: Systems Programming

**Version 0.0** · This file contains §8 through §13.

---

## 8. FFI and ABI

```ts
#[link("c")]
extern "C" function printf(format: *char, ...): int32;      // import; C varargs are permitted
extern "C" function strlen(text: *char): uintsize;
extern "C" static errno: int32;                                       // import of a C global (no initializer)
safe extern "C" static readonly BUILD_ID: uint32;                    // import; readable from safe code
opaque File;                                                               // C handle type; only behind pointers (§4.6)

export extern "C" function add_integers(left: int32, right: int32): int32 { return left + right; }
export extern "C" static invocation_count: int32 = 0;                 // export of a global (has an initializer)
export extern "C" static readonly default_port: int32 = 8080;        // export; immutable
```

- **Importing.** C varargs (`...`) are permitted. Arguments undergo the C default promotions, so conversions are written explicitly (`ratio as float64`, `count as int32`). A literal in the `...` part has no declared parameter type and takes its default type (§2.1): `printf(c"%d %f\n", 5, 3.14)` passes an `int32` and a `float64`, which are C `int` and `double`. Any other C type is written with a suffix or with `as`.
- **Exporting.** C varargs are not permitted. StaticScript varargs are homogeneous, so StaticScript functions use `...T`.
- **ABI.** Only `extern "C"` functions have a fixed ABI. Ordinary StaticScript functions use an unspecified internal ABI, which allows the compiler to pass errors, fat pointers and registers freely. They are not callable from assembly, and `sym(f)` of an ordinary function is an error.
- **Statics.** `extern "C" static` without an initializer imports a C global. With a constant initializer it defines one, and `export` makes it visible to the linker, exactly as `export` does for a function. The type shall be FFI-compatible. Reading or writing an imported static requires `unsafe`, because the compiler cannot know who else accesses it. The exception is `safe extern "C" static readonly`, for which the programmer vouches that nothing writes the value, so safe code may read it. `safe` on a mutable static is an error. An exported mutable static follows the ordinary `static` rule on the StaticScript side (§2.5).
- **`export`** on any declaration makes it visible outside the module (§13.2). On an `extern "C"` definition it also provides the unmangled C symbol. An `extern "C"` definition without `export` has internal linkage: it uses the C ABI, can serve as a `*extern "C" function` callback, and is invisible to the linker.
- **Structs cross the boundary**, by value or behind a pointer, when every field can (§4.4). The layout is always C layout, and a struct corresponds to the C struct with the same fields in the same order.
- **Nullable pointers cross.** `?*T` and `?*extern "C" function(...)` have the same representation as the C pointer (§2.6). They can be parameter and return types of imports and exports, struct fields and `extern "C" static`s. C `NULL` is `null`.
- **`*T` in a foreign signature is a promise** that the pointer is never `NULL`. The compiler does not check it, and a `NULL` arriving through a `*T` is undefined behavior. The promise applies in both directions: to the return value of an import, and to an argument that C passes to an export. The same holds for struct fields and statics that C writes. If C can produce or accept `NULL`, the type is written `?*T`. When in doubt, `?*T` is used.
- **Opaque types** (§4.6) cross as pointers: `*File` or `?*File`.
- **Classes cannot cross.** Their layout is unspecified, and they carry destructors, move rules and possibly a vtable. Data visible to C is declared as a `struct`.
- **Enumerations cannot cross.** C enumerations have no stable representation, so a StaticScript enumeration has no C counterpart. The underlying integer is passed (`value as uint8`) and converted back with a `switch` or with an `unsafe` `@bitCast`.
- **Arrays** cross only as a field of a `struct` or as the type of an `extern "C" static`. An array is never a parameter or a return type, because C does not pass arrays by value (§2.7.7).
- The following cannot cross either: `string`, slices, `own`, references (`&T`, `&readonly T` and their `?` forms, because C could retain them beyond the call, §5), `?T` of non-pointers, nested optionals such as `??*T`, and `dynamic` references. A pointer of type `*char` together with a `uintsize` replaces a string or slice.
- **C type mapping.** `int8` to `int64` and `uint8` to `uint64` are the `<stdint.h>` types `int8_t` to `int64_t` and `uint8_t` to `uint64_t`. `int8` is therefore `signed char` and `uint8` is `unsigned char`. `char` is also `unsigned char`, and C `char *` is `*char`. `intsize` is `ssize_t` and `uintsize` is `size_t`. `intptr` is `intptr_t` and `uintptr` is `uintptr_t`. `float32` is `float` and `float64` is `double`. C `char32_t` is `uint32`.
- A function pointer to a C function has type `*extern "C" function(...)`.
- An import is callable from safe code only if it is declared `safe extern "C" function`.

---

## 9. Inline assembly

Assembly operands are pinned to named registers. The compiler never chooses or moves registers on behalf of an `asm` block. Register names are those of the target architecture's assembler, for example `rax` on x86_64, `x0` on aarch64 and `a0` on riscv64. Because register sets differ between targets, assembly is selected with `#[cfg]` (§11).

### 9.1 Syntax and rules

```ts
asm {
  "assembler text"
  in  register = expression, register = expression
  out register -> place, register -> place
  clobber register, register, memory
}
```

- `in register = expression` — the compiler places the value of `expression` in `register` before the assembler text executes.
- `out register -> place` — the compiler stores the value of `register` into `place` after the assembler text executes.
- `clobber` lists the registers, and optionally `memory` or `flags`, that the assembler text modifies. The compiler saves and restores any of them that it was using.
- Any register that is neither pinned nor listed in `clobber` is preserved by the assembler text. Violating this is undefined behavior.
- The width of an operand expression shall equal the width of the named register. A pin that is impossible, because the register is reserved or the width differs, is an error.
- An `asm` block is always volatile and side-effecting. The compiler does not remove, merge or reorder it relative to other side effects, even if its outputs are unused. The compiler cannot analyze the assembler text, so no pure or reorderable form exists.
- An `asm` block inside a function requires `unsafe` (§6).
- **Global assembly** is written `global_asm { ... }` at module level and is a separate declaration, not a form of `asm`. It holds only assembler text strings: `in`, `out` and `clobber` are errors, because there is no function whose registers could be pinned. It requires no `unsafe`, since it is not inside any function and the block marks no operation that the surrounding code must vouch for. `global_asm` is legal only at module level, `asm` is legal only inside a function, and neither can be used in the other's place.
- **Naked functions.** A function marked `#[naked]` has no prologue and no epilogue. Its body consists of a single `unsafe` block that contains a single `asm` block. Parameters are read from the registers of the ABI, so a naked function shall be `extern "C"`.
- **`sym(name)`.** The text `sym(name)` inside assembler text is replaced by the mangled symbol of an `extern "C"` function or a `#[naked]` function.

### 9.2 Example: system calls on Linux

The Linux system-call convention differs for each architecture. The system-call numbers are selected with `#[cfg]`, and one `syscall3` is defined per architecture.

```ts
import { ptrToAddr, unreachable } from "intrinsics";

// System-call numbers
#[cfg(all(os = "linux", arch = "x86_64"))]
const SYS_WRITE: int64 = 1;
#[cfg(all(os = "linux", any(arch = "aarch64", arch = "riscv64")))]
const SYS_WRITE: int64 = 64;

#[cfg(all(os = "linux", arch = "x86_64"))]
const SYS_EXIT_GROUP: int64 = 231;
#[cfg(all(os = "linux", any(arch = "aarch64", arch = "riscv64")))]
const SYS_EXIT_GROUP: int64 = 94;

// x86_64: number in rax, arguments in rdi, rsi, rdx; the syscall instruction destroys rcx and r11.
#[cfg(all(os = "linux", arch = "x86_64"))]
function syscall3(syscallNumber: int64, first: int64, second: int64, third: int64): int64 {
  var result: int64 = 0;
  unsafe {
    asm {
      "syscall"
      in  rax = syscallNumber, rdi = first, rsi = second, rdx = third
      out rax -> result
      clobber rcx, r11, memory
    }
  }
  return result;
}

// aarch64: number in x8, arguments in x0, x1, x2; the result is returned in x0.
#[cfg(all(os = "linux", arch = "aarch64"))]
function syscall3(syscallNumber: int64, first: int64, second: int64, third: int64): int64 {
  var result: int64 = 0;
  unsafe {
    asm {
      "svc #0"
      in  x8 = syscallNumber, x0 = first, x1 = second, x2 = third
      out x0 -> result
      clobber memory
    }
  }
  return result;
}

// riscv64: number in a7, arguments in a0, a1, a2; the result is returned in a0.
#[cfg(all(os = "linux", arch = "riscv64"))]
function syscall3(syscallNumber: int64, first: int64, second: int64, third: int64): int64 {
  var result: int64 = 0;
  unsafe {
    asm {
      "ecall"
      in  a7 = syscallNumber, a0 = first, a1 = second, a2 = third
      out a0 -> result
      clobber memory
    }
  }
  return result;
}

// Portable code built on syscall3
function writeText(fileDescriptor: int32, text: string): int64 {
  let address: uintptr = ptrToAddr<char>(text.data);
  return syscall3(SYS_WRITE, fileDescriptor as int64, address as int64, text.length as int64);
}

function exitProcess(status: int32): never {
  syscall3(SYS_EXIT_GROUP, status as int64, 0, 0);
  unreachable();
}
```

### 9.3 Example: instructions without operands

An architecture-specific hint is selected with `#[cfg]`, with a portable fallback for other targets.

```ts
#[cfg(arch = "x86_64")]
function spinLoopHint(): void {
  unsafe { asm { "pause" } }
}

#[cfg(arch = "aarch64")]
function spinLoopHint(): void {
  unsafe { asm { "yield" } }
}

#[cfg(not(any(arch = "x86_64", arch = "aarch64")))]
function spinLoopHint(): void { }
```

### 9.4 Example: reading a timestamp counter

Each architecture exposes its counter differently. On x86_64, `rdtsc` writes the low half to `rax` and the high half to `rdx`, which are combined in StaticScript.

```ts
#[cfg(arch = "x86_64")]
function readTimestampCounter(): uint64 {
  var low: uint64 = 0;
  var high: uint64 = 0;
  unsafe {
    asm {
      "rdtsc"
      out rax -> low, rdx -> high
    }
  }
  return (high << 32) | low;
}

#[cfg(arch = "aarch64")]
function readTimestampCounter(): uint64 {
  var ticks: uint64 = 0;
  unsafe {
    asm {
      "mrs x0, cntvct_el0"
      out x0 -> ticks
    }
  }
  return ticks;
}

#[cfg(arch = "riscv64")]
function readTimestampCounter(): uint64 {
  var ticks: uint64 = 0;
  unsafe {
    asm {
      "rdtime a0"
      out a0 -> ticks
    }
  }
  return ticks;
}
```

### 9.5 Example: global assembly for a program entry point

The entry symbol and the initial stack conventions depend on the architecture. `global_asm` transfers control to an `extern "C"` function, whose symbol is inserted with `sym`.

```ts
export extern "C" function program_entry(): never {
  exitProcess(0);
}

#[cfg(arch = "x86_64")]
global_asm {
  ".globl _start"
  "_start:"
  "  xor ebp, ebp"
  "  and rsp, -16"
  "  call sym(program_entry)"
}

#[cfg(arch = "aarch64")]
global_asm {
  ".globl _start"
  "_start:"
  "  mov x29, #0"
  "  bl sym(program_entry)"
}

#[cfg(arch = "riscv64")]
global_asm {
  ".globl _start"
  "_start:"
  "  li fp, 0"
  "  call sym(program_entry)"
}
```

### 9.6 Example: naked functions

A naked function consists only of assembler text and follows the C ABI of its target. The following function returns the sum of two `int32` arguments.

```ts
#[cfg(all(arch = "x86_64", not(os = "windows")))]
#[naked]
export extern "C" function add_integers(left: int32, right: int32): int32 {
  unsafe {
    asm {
      "lea eax, [rdi + rsi]"
      "ret"
    }
  }
}

#[cfg(arch = "aarch64")]
#[naked]
export extern "C" function add_integers(left: int32, right: int32): int32 {
  unsafe {
    asm {
      "add w0, w0, w1"
      "ret"
    }
  }
}

#[cfg(arch = "riscv64")]
#[naked]
export extern "C" function add_integers(left: int32, right: int32): int32 {
  unsafe {
    asm {
      "addw a0, a0, a1"
      "ret"
    }
  }
}
```

---

## 10. Concurrency

Atomicity and volatility are **properties of an access**, not of a type or a variable. The language has no `atomic` or `volatile` keyword, and neither `core` nor any other library provides an `Atomic<T>` or a `Volatile<T>` type that the compiler treats specially. A variable is declared with its ordinary type. Each access states how it is performed, by calling an intrinsic from `intrinsics` (§12.2). The memory orders are the constants `Relaxed`, `Acquire`, `Release`, `AcqRel` and `SeqCst` from the same module. They are not an enumeration.

### 10.1 Atomic access

```ts
import { atomicFetchAdd, atomicLoad, atomicStore, atomicCompareExchange, refToPtr, SeqCst, Acquire, Release, Relaxed } from "intrinsics";

static counter: int32 = 0;     // an ordinary mutable static: there is no atomic keyword

function increment(): int32 {
  unsafe {
    return atomicFetchAdd<int32>(refToPtr<int32>(&counter), 1, SeqCst);   // this access is atomic
  }
}

function brokenIncrement(): void {
  unsafe { counter += 1; }          // compiles, but this access is plain: a data race if another thread touches counter, which is undefined behavior
}

static lockWord: uint32 = 0U;

function tryLock(): bool {
  unsafe {
    var expected: uint32 = 0U;
    return atomicCompareExchange<uint32>(
      refToPtr<uint32>(&lockWord), refToPtr<uint32>(&expected), 1U, Acquire, Relaxed);
  }
}

function unlock(): void {
  unsafe { atomicStore<uint32>(refToPtr<uint32>(&lockWord), 0U, Release); }
}
```

- The access is atomic and the object is not. Nothing in the type or in the declaration of `counter` prevents a plain read or write elsewhere, and a plain access that is concurrent with an atomic one is a data race (§6). Every use of the object is therefore `unsafe`, because the compiler cannot prove that all concurrent accesses are atomic. A safe interface is built around the object (§10.3).
- The pointer is obtained with `refToPtr` (§12.2). The intrinsics take a raw `*T`, never a reference.

### 10.2 Volatile access

```ts
import { volatileLoad, volatileStore } from "intrinsics";

const ADDR: uintptr = 0x04000000;
static readonly PADDR: *char = @bitCast<*char>(ADDR);    // a fixed address; the value is a non-zero constant

function put(): void {
  unsafe { volatileStore<char>(PADDR, 'A'); }              // volatile: never elided, merged or reordered
}

function enable(register: *uint32): void {
  unsafe {
    let status: uint32 = volatileLoad<uint32>(register);
    volatileStore<uint32>(register, status | 1U);   // volatile
    *register = 1U;                                       // plain: the compiler may merge this store with a neighbor or remove it
  }
}
```

- The access is volatile and the address is not. `volatileStore<int32>(register, 1)` and `*register = 1` name the same location, and only the first is guaranteed to reach the device.

### 10.3 Safe wrappers are ordinary classes

A safe interface for an atomic or volatile location is **user or library code**, written with the raw intrinsics. The class makes the value or the address private, so that the only way to reach it is through methods whose `unsafe` blocks perform the accesses correctly. The compiler gives these classes no special treatment, apart from the attribute `#[interior_mutable]` described below.

A volatile wrapper holds only the address, so it needs nothing from the compiler:

```ts
import { volatileLoad, volatileStore } from "intrinsics";

const UART_ADDR: uintptr = 0x04000000;

class Uart {
  private static readonly DATA: *uint32 = @bitCast<*uint32>(UART_ADDR);   // the address is private to the class

  static write(value: uint32): void {
    unsafe { volatileStore<uint32>(Uart::DATA, value); }
  }

  static read(): uint32 {
    unsafe { return volatileLoad<uint32>(Uart::DATA); }
  }
}
```

An atomic wrapper owns the value, and its methods mutate it through a shared reference. That is permitted only for a class marked `#[interior_mutable]`:

```ts
import { atomicFetchAdd, atomicLoad, readonlyRefToPtr, SeqCst } from "intrinsics";

#[interior_mutable]
class Counter {
  private value: int32;                  // private: no plain access exists outside this class
  constructor(initial: int32) { this.value = initial; }

  readonly increment(): int32 {
    let address: *int32 = readonlyRefToPtr<int32>(&readonly this.value);   // creating the pointer is safe; using it is not
    unsafe { return atomicFetchAdd<int32>(address, 1, SeqCst); }
  }

  readonly get(): int32 {
    let address: *int32 = readonlyRefToPtr<int32>(&readonly this.value);
    unsafe { return atomicLoad<int32>(address, SeqCst); }
  }
}

static readonly hits: Counter = Counter(0);   // readable from any code; the methods are safe to call

function onRequest(): void { hits.increment(); }
```

- **`#[interior_mutable]`** (§11) marks a class whose fields its `readonly` methods may write through a pointer obtained from `readonlyRefToPtr`. The compiler places instances in writable storage, even for a `static readonly`, and does not assume that the fields are unchanged while a `&readonly` borrow is live. On any other class such a write is undefined behavior.
- **The order is a constant.** A wrapper cannot forward a run-time order to an intrinsic (§12.2). `Counter` fixes `SeqCst`. A wrapper that offers several orders declares one method for each, or takes the order as a `const` generic parameter.

### 10.4 Threads

Threads come from `std`, or are user-defined through `asm`:

```ts
function runJob(job: own Job): void { /* ... */ }

let thread: Thread = Thread::spawn<Job>(runJob, new Job());     // Job: Send, the built-in marker (§4.8)
thread.join();
```

  - The entry function is an ordinary function together with an `own` payload.
  - `Mutex`, `Condvar` and similar types are library code built on the atomic intrinsics (§10.1, §10.3).

---

## 11. Attributes

The syntax `#[attribute]` applies to the next item. The syntax `#![attribute]` applies to the enclosing module or crate.

| Attribute | Meaning |
|---|---|
| `#![no_std]` | Link only `core` (no heap, no operating system) |
| `#![forbid(unsafe)]` | Reject `unsafe` in this crate |
| `#[naked]` | No prologue or epilogue; the body is only `asm` (§9) |
| `#[must_use]` | Warn if the result is ignored |
| `#[cfg(predicate)]` | Conditional compilation (§11.1) |
| `#[section("name")]` | Place the item in a linker section |
| `#[packed]`, `#[align(N)]` | Layout control for a `struct` |
| `#[inline(always \| never)]`, `#[cold]` | Optimizer hints |
| `#[export_name("name")]`, `#[link_name("name")]`, `#[link("library")]` | Symbol control |
| `#[weak]`, `#[used]` | Linkage |
| `#[thread_local]` | Per-thread `static` |
| `#[interior_mutable]` | On a class: its `readonly` methods may write its fields through a pointer from `readonlyRefToPtr`. The class is never placed in read-only storage (§10.3) |
| `#[entry]` | Program entry under `no_std` |
| `#[panic_handler]` | The panic function |
| `#[global_allocator]` | Marks the module-level `static` whose type implements `Allocator`. `new` and `delete` call it (§4.1) |
| `#[interrupt("kind")]` | Target interrupt calling convention |
| `#[deprecated("message")]`, `#[test]` | Tooling |

### 11.1 Conditional compilation: `#[cfg]`

`#[cfg(predicate)]` includes the item that follows it only if the predicate is true for the compilation target. An item whose predicate is false is removed before name resolution and type checking. Several items of the same name may therefore be declared under mutually exclusive predicates.

| Predicate | True when |
|---|---|
| `os = "name"` | the target operating system is `name`, for example `"linux"`, `"macos"` or `"windows"` |
| `arch = "name"` | the target architecture is `name`, for example `"x86_64"`, `"aarch64"` or `"riscv64"` |
| `all(p1, p2, ...)` | every listed predicate is true |
| `any(p1, p2, ...)` | at least one listed predicate is true |
| `not(p)` | the predicate `p` is false |

```ts
#[cfg(os = "windows")]
static readonly PATH_SEPARATOR: char = '\\';

#[cfg(not(os = "windows"))]
static readonly PATH_SEPARATOR: char = '/';

#[cfg(all(os = "linux", any(arch = "x86_64", arch = "aarch64")))]
function pageSize(): uintsize { return 4096US; }

#[cfg(all(os = "macos", arch = "aarch64"))]
function pageSize(): uintsize { return 16384US; }
```

Several attributes may precede one item, as in `#[cfg(arch = "aarch64")] #[naked]` (§9.6).

---

## 12. Intrinsics

An intrinsic is an operation that the compiler implements itself, because it cannot be written in the language: it needs a machine instruction, the compiler's knowledge of a type, or the compiler's view of the call site. There are two kinds, which are reached in different ways:

- **Magic intrinsics** are written with a leading `@` and are always available. They are not imported (§12.1).
- **Ordinary intrinsics** and the marker interfaces come from the compiler-provided module **`intrinsics`** and are **imported by name** (§12.2, §13.2).

```ts
import { leak, adopt } from "intrinsics";

const BUFFER_BYTES: uintsize = @sizeOf<Player>() * 100;   // @ marks a magic intrinsic; nothing is imported
unsafe { let player: own Player = adopt<Player>(rawPlayer); }  // an ordinary intrinsic is imported and called without @
```

**The `@` rule.** An intrinsic whose signature, or whose checking, cannot be written as a StaticScript function is **magic**, and every call to it is written with a leading `@`: `@sizeOf<T>()`, `@offsetOf<Node>(next)`, `@bitCast<int32>(value)`. The `@` shows the reader and the parser that the call is not an ordinary function call. All other intrinsics have signatures that could be written in StaticScript, and only their bodies are machine-specific. They are called like functions: `volatileLoad`, `atomicFetchAdd`, `leak`, `panic`.

The character `@` appears only inside an expression, directly before the name of a magic intrinsic, and the call is always evaluated at compile time. A declaration shall not begin with `@`. Configuration of an item uses attributes, `#[attribute]` (§11).

**Namespaces.**

- The `@` selects a separate namespace. `@sizeOf` is looked up in a fixed table inside the compiler. It is never looked up among the names of the program and never hides or adds one. A program may declare or import its own `sizeOf`, and the two coexist:

  ```ts
  import { sizeOf } from "./memory";                        // an ordinary import; unrelated to the intrinsic

  function alignOf<T>(): uintsize { return 8US; }      // an ordinary function

  let intrinsicSize: uintsize = @sizeOf<Point>();      // the intrinsic
  let librarySize: uintsize = sizeOf<Point>();         // the function from ./memory
  let intrinsicAlign: uintsize = @alignOf<Point>();    // the intrinsic, not the function above
  ```

- Nothing is imported for a magic intrinsic. `import { sizeOf } from "intrinsics"` is an error, because `intrinsics` does not export it.
- No program name can begin with `@`, so a magic intrinsic can be added to the language without colliding with any program.
- A magic intrinsic is the one name available without an import. It is part of the call syntax, as `new` is, and is not a name in a scope.
- Ordinary intrinsics are imported. They are bare names that look like functions, and the import line identifies the dependence of a file on the compiler. A program may use `trap`, `leak` or `panic` as its own names when it does not import them.

The module name is `intrinsics`. The bare names `core`, `alloc`, `std` and `intrinsics` denote crates, and a program shall not define a crate with one of these names.

The module `intrinsics` contains three things that ordinary code cannot define:

- **Ordinary intrinsics**, listed in §12.2.
- **Memory-order constants:** `Relaxed`, `Acquire`, `Release`, `AcqRel` and `SeqCst` (§12.2). They are constants and not an enumeration.
- **Marker interfaces:** `Plain`, `Zeroable` and `Send` (§4.8).

Intrinsics have no knowledge of library types. They operate on primitives and raw pointers. Atomicity and volatility are properties of the access, so the intrinsics are the whole mechanism, and any typed or safe interface around them is ordinary code (§10.3).

### 12.1 Magic intrinsics: `@`

There are five magic intrinsics. None of them is imported.

| Magic intrinsic | Result | Requires `unsafe` |
|---|---|---|
| `@sizeOf<T>()` | `uintsize` | no; constant expression |
| `@alignOf<T>()` | `uintsize` | no; constant expression |
| `@offsetOf<T>(field)` | `uintsize` | no; constant expression |
| `@bitCast<T>(value)` | `T` | only if `T` has invalid bit patterns, or `T` is a raw pointer and `value` is not a non-zero constant (§6) |
| `@ptrCast<P>(pointer)` | `P`, a pointer type `*U` | no |

```ts
struct Header { tag: uint8; length: uint32; }

const HEADER_SIZE: uintsize = @sizeOf<Header>();               // 8
const LENGTH_OFFSET: uintsize = @offsetOf<Header>(length);     // 4
const TABLE_BYTES: uintsize = @sizeOf<Header>() * 100;         // an ordinary constant expression around a magic intrinsic
```

- **Reason for magic status.** `@sizeOf`, `@alignOf` and `@offsetOf` read the layout of a type or a field name at compile time, which no function can do. `@bitCast` and `@ptrCast` take the source type from the argument and check it against the target, and type inference is performed nowhere else in the language.
- **Syntax.** `@` is written directly before the name, with no space, and the remainder is an ordinary generic call: `@sizeOf<T>()`. Names are written in camelCase like every other function. The following are errors: placing `@` before anything that is not a magic intrinsic (an ordinary intrinsic, a user function, a variable or an unknown name), importing a magic name from `intrinsics`, and writing `@` before a declaration. The expression `sizeOf<T>()` without `@` is not a call to the intrinsic. It is an ordinary name, which is an error unless the program declares one.
- **No shadowing, aliasing or re-export.** There is no binding to rename or export. A program's own `sizeOf` never changes the meaning of `@sizeOf`.
- **Not values.** A magic intrinsic has no address, so `let sizeFunction: *function(): uintsize = @sizeOf;` is an error (§12.2).
- **Constant expressions.** `@sizeOf`, `@alignOf` and `@offsetOf` are constant expressions. So is `@bitCast` when its operand is a constant expression. They can be used in `const` declarations, in `static` initializers, in array lengths and in `const` generic arguments. No ordinary intrinsic is a constant expression.
- **`@sizeOf` and `@alignOf`.**
  - `@sizeOf<string>()` equals `2 * @sizeOf<intsize>()`, and `@sizeOf<own T>()` equals the size of one pointer.
  - On an `opaque` type they are errors (§4.6).
  - For a struct the values are fixed by its C layout. For a class they are valid for the current compilation, and the layout is not guaranteed across compiler versions.
- **`@offsetOf` takes a name, not a value.** The `@` indicates that the single argument is a bare identifier. It is read as a field name and is never looked up as a variable.
  - The argument is a bare field name and not a string. A misspelling is an unknown-name error, tools that rename and find references can see it, and visibility is checked (`private` fields can be named only inside the class). The same convention applies to the other name-taking forms: `from parameter`, `sym(name)` and `T::name()`.
  - `field` is one field declared on `T` or inherited from a base class. Static fields, methods and nested paths (`outer.inner`) are errors. For a nested field, two `@offsetOf` expressions are added.
  - `T` shall be a struct or a class.
- **`@bitCast<T>(value)`** reinterprets the bits of `value` as `T`. The source type is the type of `value`, so only the target is written, and a literal `value` has its default type (§2.1). The two sizes shall be equal, which is checked at compile time. `unsafe` is required only when `T` has invalid bit patterns (`bool`, enumerations, references, `own`), as stated in §6 (`char` has none, so `@bitCast<char>(value)` is safe), or when `T` is a raw pointer `*U` and `value` is not a constant expression: a raw pointer is never null, so the compiler accepts an integer constant only if it is not 0. This is the form for a fixed address in an initializer: `static readonly PADDR: *char = @bitCast<*char>(ADDR);`. Elsewhere an address is turned into a pointer with `addrToPtr` in `unsafe`.
- **`@ptrCast<P>(pointer)`** converts any raw pointer `pointer: *V` into the pointer type `P`, which is written in full in the same way as the target of `@bitCast`: `@ptrCast<*File>(pointer)`. It produces only a raw pointer, and every use of that pointer is still `unsafe`, so the cast itself needs no `unsafe`. It checks neither alignment nor type.

### 12.2 Ordinary intrinsics

```ts
import { volatileStore, atomicFetchAdd } from "intrinsics";
```

`intrinsics` is built into the compiler. It has no source file, it is available under `#![no_std]`, and `core` is built on top of it. Importing a name that it does not export is an error. The table below and the markers (§4.8) constitute the whole module. The magic intrinsics (§12.1) are not part of it. The intrinsics below are **ordinary**: their signatures are expressible in StaticScript and only their bodies belong to the compiler, so they are called without `@`.

| Intrinsic | Requires `unsafe` |
|---|---|
| `volatileLoad<T: Plain>(pointer: *T): T` | yes |
| `volatileStore<T: Plain>(pointer: *T, value: T): void` | yes |
| `atomicLoad<T>(pointer: *T, order: uint32): T` | yes |
| `atomicStore<T>(pointer: *T, value: T, order: uint32): void` | yes |
| `atomicExchange<T>(pointer: *T, value: T, order: uint32): T` | yes |
| `atomicCompareExchange<T>(pointer: *T, expected: *T, desired: T, success: uint32, failure: uint32): bool` | yes |
| `atomicFetchAdd<T>`, `atomicFetchSub<T>`, `atomicFetchAnd<T>`, `atomicFetchOr<T>`, `atomicFetchXor<T>` with `(pointer: *T, value: T, order: uint32): T` | yes |
| `atomicFence(order: uint32): void` | no |
| `refToPtr<T>(reference: &T): *T` and `readonlyRefToPtr<T>(reference: &readonly T): *T` | no |
| `ptrToAddr<T>(pointer: *T): uintptr` | no |
| `addrToPtr<T>(address: uintptr): *T` | yes |
| `stringFromRaw(data: *char, length: uintsize): string` | yes |
| `sliceFromRaw<T>(data: *T, length: uintsize): [T]` and `readonlySliceFromRaw<T>(data: *T, length: uintsize): readonly [T]` | yes |
| `addOverflow<T>(left: T, right: T): ?T`, `subOverflow<T>`, `mulOverflow<T>` | no |
| `panic(message: string): never`, `unreachable(): never` | no |
| `trap(): never` | no |
| `leak<T>(value: own T): *T` | no |
| `adopt<T>(pointer: *T): own T` | yes |
| `leakArray<T>(value: own [T]): [T]` | no |
| `adoptArray<T>(data: [T]): own [T]` | yes |

The module also exports the **memory-order constants** `Relaxed`, `Acquire`, `Release`, `AcqRel` and `SeqCst`, each of type `uint32`. They are imported like the intrinsics: `import { atomicFetchAdd, SeqCst } from "intrinsics";`. Their numeric values are not specified.

Rules:

- **Intrinsics are not declared in source.** The signature belongs to the compiler, so a source file cannot give an intrinsic a body, change its signature or declare one that does not exist. A function with a body is an ordinary function and not an intrinsic.
- **Direct calls only.** An intrinsic has no address. It cannot be assigned to a variable, converted to a function pointer, passed as an argument or given to `sym`. It cannot be overloaded. `core` wraps an intrinsic by calling it from an ordinary function.
- **Exact names only: no alias and no re-export.** This applies to the memory-order constants as well. `import { trap as abort } from "intrinsics"` is an error, and so is exporting an imported intrinsic under its own name or under an alias. Every use of an intrinsic can therefore be found by its real name, and a library cannot make its interface promise a compiler operation. `intrinsics` can be imported from every module of every crate, including under `#![no_std]`, so a re-export would add nothing. A library that wishes to offer an intrinsic wraps it in an ordinary function, as `core` does. The same applies to the marker interfaces. This is the one exception to the general rules for `as` and re-export in §13.2.
- **Type arguments are always written.** `volatileStore<int32>(address, 1)`. Nothing is inferred. `value` is an argument, so a number literal there has its default type (§2.1): `1` is an `int32`, which suits `<int32>` and `<int64>`, and `<uint32>` needs `1U`. (The two casts that infer a source type are the magic intrinsics `@bitCast` and `@ptrCast`, §12.1.)
- **Atomic and volatile are properties of the access.** The type and the declaration of the pointee carry neither property. A location may be read with `atomicLoad` in one place and with `*pointer` in another, and the program is responsible for never making a plain access concurrent with an atomic one. A plain access to a location that is also accessed with `volatileStore` may be merged or removed by the compiler.
- **Constraints on `T`** are checked at monomorphization:
  - Atomics accept the integer types (`int8` to `int64`, `uint8` to `uint64`, `intsize`, `uintsize`, `intptr` and `uintptr`), `bool`, `*U` and `?*U`. They do not accept `char` (use `uint8`), floating-point types, enumerations or classes. `atomicFetch*` accept integers only. The target shall support atomic operations of that width.
  - Volatile operations accept any `Plain` type.
  - `addOverflow` and its siblings accept integers only.
- **Memory orders are constants.** `order`, `success` and `failure` shall be one of the five constants `Relaxed`, `Acquire`, `Release`, `AcqRel` and `SeqCst`, or a `const` initialized from one of them. A run-time value, or any other value such as a literal, is an error, because the compiler selects the instruction at compile time and the numeric values are unspecified. Combinations that the memory model forbids are errors: Release or AcqRel on a load, Acquire or AcqRel on a store, Relaxed on a fence, and a `failure` order of Release or AcqRel or one stronger than `success`.
- **The caller's promise.** Within `unsafe`, `pointer` shall be aligned for `T` and point to a live `T`. `atomic*` additionally requires natural alignment. Violating the promise is undefined behavior (§6).
- **`atomicCompareExchange`** compares `*pointer` with `*expected`. If they are equal, it stores `desired` and returns `true`. Otherwise it writes the loaded value into `*expected` and returns `false`.
- **Effects.** Volatile accesses are never elided, merged, duplicated or reordered relative to each other or to `asm`. Atomics follow the C++11 memory model for the given order. Neither kind is a constant expression.
- **Lowering (informative).** Where the compiler emits C, the atomic intrinsics lower to the `__atomic_*` built-ins (`__atomic_load_n`, `__atomic_store_n`, `__atomic_exchange_n`, `__atomic_compare_exchange_n`, `__atomic_fetch_add` and so on, and `__atomic_thread_fence`), the memory-order constants to `__ATOMIC_RELAXED`, `__ATOMIC_ACQUIRE`, `__ATOMIC_RELEASE`, `__ATOMIC_ACQ_REL` and `__ATOMIC_SEQ_CST`, and a volatile access to a dereference through a `volatile`-qualified pointer.
- **Ownership.** `leak<T>(value: own T): *T` consumes the owner (§5, Rule 1) and returns a raw pointer. The object is never destroyed unless it is adopted again. `leak` is safe, because leaking cannot cause undefined behavior. `adopt<T>(pointer: *T): own T` is the reverse operation and requires `unsafe`: the caller promises that `pointer` came from `leak<T>` (or from `new` with the global allocator) and that nothing has released, adopted or continued to use it since. `leakArray` and `adoptArray` do the same for `own [T]` and `[T]`. The slice returned by `leakArray` has no source, like the result of `sliceFromRaw`. `T` shall be a sized type that is neither `opaque` nor `dynamic`, so an `own dynamic I` cannot be leaked.
- **Panics.** `panic(message: string): never` and `unreachable(): never` call the `#[panic_handler]` (§7.1) with the source location filled in, which is why they are intrinsics. `unreachable()` has a fixed message and is a checked panic. It is never an optimizer hint and never undefined behavior. `trap(): never` executes the trap instruction of the target immediately and does not call the handler.
- **Pointer casts.** `refToPtr` and `readonlyRefToPtr` produce only a raw pointer, and every use of that pointer is still `unsafe`, so they need no `unsafe` themselves (`@ptrCast` is the same, §12.1). The pointer obtained from `refToPtr<T>(&variable)` is not tracked by the exclusivity rules of §5. The proof is owed where the pointer is dereferenced.
- **Integer casts.** `ptrToAddr` is safe, because an address is only a number. `addrToPtr` requires `unsafe` (§6), because it can construct a null `*T`, which is undefined behavior. The address has type `uintptr`, and as an argument its literal needs a suffix, because no default type converts to `uintptr`: `addrToPtr<uint32>(0x4000_0000UP)`. The result is a `*T`, so the caller promises that the address is not 0. A constant 0 is an error.
- **Raw views.** `stringFromRaw`, `sliceFromRaw` and `readonlySliceFromRaw` build a view from `(data, length)`. Like `core::emptySlice`, the result has no source, so it can be returned from anywhere. The caller promises that `length` elements are valid, aligned and live for every use. For `stringFromRaw` the bytes shall live for the whole program (§2.3). They are not validated and need not be valid UTF-8. For `sliceFromRaw`, the mutable form, nothing else may access the elements while the slice is live.
- **Library types are unknown to intrinsics.** The intrinsics take raw pointers and primitives. A typed wrapper is ordinary code (§10.3).

```ts
import { volatileLoad, volatileStore } from "intrinsics";

function setBit(register: *uint32, bit: uint32): void {
  unsafe {
    let current: uint32 = volatileLoad<uint32>(register);
    volatileStore<uint32>(register, current | 1U << bit);
  }
}
```

The following statements are ill-formed:

```ts
import { volatileLoad, volatileStore, atomicLoad, atomicFetchAdd, Relaxed, Release } from "intrinsics";

function illFormedIntrinsicUses(address: *int32, counter: *uint32, ratio: *float32, order: uint32): void {
  let store: *function(*int32, int32): void = volatileStore;   // error: an intrinsic has no address
  volatileStore<int32>(address, 1);                               // error: outside unsafe
  volatileStore(address, 1);                                           // error: type arguments are always written
  atomicFetchAdd<uint32>(counter, 1U, order);                     // error: the order is not a constant
  atomicFetchAdd<uint32>(counter, 1U, 4U);                       // error: a literal is not a memory order; write SeqCst
  atomicLoad<uint32>(counter, Release);                            // error: Release is not valid for a load
  atomicFetchAdd<float32>(ratio, 1.0F, Relaxed);                           // error: float32 is not an atomic type
  let size: uintsize = sizeOf<Header>();                            // error: sizeOf is not in scope; the intrinsic is @sizeOf
  let value: uint32 = @volatileLoad<uint32>(counter);        // error: volatileLoad is an ordinary intrinsic; no @
  let misspelled: uintsize = @sizeof<Header>();                     // error: no magic intrinsic sizeof; the name is sizeOf
}

import { trap as abort } from "intrinsics";                              // error: intrinsics cannot be aliased
import { SeqCst as Strongest } from "intrinsics";                        // error: the memory-order constants cannot be aliased either
export { volatileStore } from "intrinsics";                               // error: intrinsics cannot be re-exported
import { sizeOf } from "intrinsics";                                      // error: magic intrinsics are not imported
```

`core::convert<T>(value): ?T` is not an intrinsic. It is an ordinary function in `core`.

---

## 13. Standard library layering and modules

### 13.1 Libraries

- **`core`**: no allocation and no operating system. It provides primitives, the `Allocator` interface, `Iterable`, `IterableRef`, `Clone`, `PanicInfo`, slice and string helpers, the `Utf8` interface and UTF-8 validation, UTF-8, UTF-16 and UTF-32 transcoding, and `convert`. Mathematical functions are provided by separate libraries and are imported.
- **`intrinsics`**: provided by the compiler, with no source file, and available even under `#![no_std]`. It contains the ordinary intrinsics (atomics, volatile access and others), the memory-order constants `Relaxed`, `Acquire`, `Release`, `AcqRel` and `SeqCst`, and the markers `Plain`, `Zeroable` and `Send`. The magic intrinsics (`@sizeOf`, `@alignOf`, `@offsetOf`, `@bitCast`, `@ptrCast`) are not part of the module. They are always available through `@`. `core` is built on it (§12).
- **`alloc`**: `String`, `Vec<T>`, `HashMap<K, V>`, `Stack<T>` and similar types. It requires a `#[global_allocator]`.
- **`std`**: operating-system bindings, I/O, threads and the default allocator.

Nothing is in scope without an import, apart from the magic intrinsics, which are part of the call syntax (§13.2.5). A crate name is a namespace, so an item can also be named in place with `::` and without an import: `core::convert<T>(value)`. This is a qualified name and not an import form (§13.2.1).

### 13.2 Modules

A **module** is one source file. A **crate** is a set of modules compiled together under one name, with one root module. A program is one entry module and every module reachable from it through imports. All of it is found, checked and compiled at compile time. No module is located, loaded or run at run time.

#### 13.2.1 Import, export and re-export

StaticScript has one import form, one re-export form and one export form.

```ts
import { add, sub as subtract } from "./math";          // import; as renames the local name
export { add, sub as minus } from "./math";             // re-export, optionally under another name
export function area(radius: float32): float32 { /* ... */ }   // export, written before the declaration
```

- **Import.** `import { item, item as alias, ... } from "specifier";`
  - The list has at least one item. A trailing comma is permitted. An item is listed once.
  - `as` renames only the local binding. The alias denotes the same declaration, and an alias of an overloaded function name renames every overload (§13.2.4).
  - The same specifier may appear in several `import` declarations.
  - An `import` is a top-level declaration (§3). It can appear anywhere at module level, in any order, because top-level declarations may be referenced in any order.
  - An imported name is a module-level name like any declaration. Binding the same name twice in one module, by import or by declaration, is an error.
  - An import does not export. An imported name is visible only in the importing module.
- **Re-export.** `export { item, item as alias, ... } from "specifier";` makes the named declarations visible to importers of this module, under the given names. It binds nothing in the re-exporting module. A module that wants to use the name also imports it.
- **Export.** `export` is written before a declaration: `function`, `class`, `struct`, `opaque`, `enum`, `interface`, `type`, `const`, `static` or `extern`. It cannot be written before `import`, `implement` or `global_asm`. An `export extern "C"` definition also provides the unmangled C symbol (§8), and the two meanings are independent.
- **Visibility.** A declaration without `export` is private to its module.

**Not supported from TypeScript.** Only the named `import { ... } from` form is taken over from TypeScript's module system. Default imports and exports, namespace imports (`import * as`) and `export *`, side-effect imports, type-only imports and exports, import attributes, `import()` expressions, `import x = ...` and `require` are all errors. So is `export { name };` without `from`, because a declaration is exported where it is declared and each export has one spelling. The reason is the same in every case: a module is fully resolved at compile time, runs no code, and shows every name that it uses. There is no type erasure either, so a type is imported like any other name.

#### 13.2.2 Specifiers

A specifier is a string literal. It is never computed, never a `c"..."` literal and never the name of a `const`.

| Specifier | Denotes |
|---|---|
| `"./name"`, `"../name"`, `"./dir/name"` | the file `name.ss`, relative to the directory of the importing file |
| `"crate"` | the root module of the crate named `crate` |
| `"crate/path"` | the file `path.ss`, relative to the directory of the crate's root module |

- The segments are separated by `/`. A segment consists of letters, digits, `_` and `-`. Names are case sensitive.
- A relative specifier starts with `./` or `../`. `..` may appear only as leading segments, and a path that leaves the directory of the crate's root module is an error.
- The extension is never written, so `"./math.ss"` is an error. There are no `index` files, and a directory cannot be imported.
- A specifier that does not start with `.` is a crate path, and its first segment shall be the name of a crate. The names `core`, `alloc`, `std` and `intrinsics` are the library crates (§13.1). A relative specifier never names a crate, and a crate path never names a file by its location.
- **Crates are fixed by the build.** The set of crates and the root file of each are given to the compiler, and no search takes place. With the command below, `"geometry"` denotes `geometry/lib.ss` and `"geometry/vector"` denotes `geometry/vector.ss`.

```
ssc main.ss --crate geometry=geometry/lib.ss -o main
```

- The specifier `"intrinsics"` is resolved by the compiler and has no file (§12.2).
- A specifier that names no file or crate is an error.

#### 13.2.3 Export and the public interface

- An exported declaration shall not mention a non-exported type of the same crate in its public interface. The public interface is the parameter and return types of an exported function, the field types of an exported `struct`, the base class and the `public` and `protected` members of an exported class, the target of an exported `type`, and the type of an exported `const` or `static`. This keeps every type that a caller can obtain nameable by the caller. `private` members are not part of the interface.
- Exporting a `class`, `struct` or `enum` exports the type with its members. Members are not imported or exported separately: `Stack<int32>::create()` and `Color::Green` are reached through the imported type.
- The methods of an inherent `implement S` block (§4.4) belong to the type and are visible wherever `S` is visible.
- `export` is separate from `public`, `private` and `protected` (§4). Those control the members of a class, and `export` controls module-level declarations.
- An `implement I for T` block is never exported or imported. It is part of the program as soon as its module is, and the coherence rule (§4.3) guarantees that at most one exists. §13.2.5 says when its methods can be called.

#### 13.2.4 Names, overloads and re-exports

- A module-level name denotes all declarations of that name in the module. For a function this is every overload (§3). A name of any other kind has one declaration, and a second declaration with the same name is an error.
- `import { f } from "m"` imports every **exported** overload of `f` in `m`. Overloads that are not exported are invisible to the importer. If no declaration of that name is exported, the import is an error.
- A re-export is transparent: `export { Circle as RoundShape } from "./shapes"` makes `RoundShape` denote the same declaration as `Circle`, not a copy. Two names for one type are one type.
- A re-export chain is followed to the original declaration. A name shall not be re-exported through a chain that returns to itself.
- `intrinsics` is the exception: its names cannot be aliased or re-exported (§12.2).

```ts
// text.ss
export function show(value: int32): string { /* ... */ }
export function show(value: bool): string { /* ... */ }
function show(value: float32): string { /* ... */ }        // private overload

// main.ss
import { show as render } from "./text";                // render(int32) and render(bool); the float32 overload is not visible
```

#### 13.2.5 Name lookup

- Nothing is in scope without a declaration or an import (§13.1). The magic intrinsics are part of the call syntax and are not names (§12).
- **Interfaces and their methods.** A method that comes from an `implement I for T` block can be called only where `I` is in scope, imported or declared in the module. A method declared in a class body or in an inherent `implement S` block is part of the type and needs no import. A static call on a concrete type searches the interfaces that are in scope (§4.3). Inside a generic, the interfaces in the constraints of `T` are in scope.
- **Operators and `new`.** `new`, `delete`, `for ... of` and the built-in interfaces need no import to be used by the compiler. Only a program that writes the name of `Iterable`, `Clone` or a marker interface imports it (§4.8).

```ts
import { Utf8 } from "core";

function isText(bytes: string): bool {
  return bytes.isValidUtf8();      // ok: Utf8 is in scope. Without the import this call is an error (§2.3)
}
```

#### 13.2.6 Cycles

- Modules may import each other, directly or through a chain. A module has no initialization order and executes nothing, so a cycle has no meaning at run time and is permitted.
- A cycle does not relax any other rule. A type that contains itself by value, through any chain of modules, has infinite size and is an error. Constants and `static` initializers that depend on each other in a cycle are an error. Functions that call each other are always valid (§3).

#### 13.2.7 Compilation

- The compiler starts at the entry module (the file named on the command line, which contains `function main` or the `#[entry]` function, §3) and follows every `import` and re-export. A file that is not reached is not read, so it is not checked and cannot cause an error.
- `#[cfg]` is applied before name resolution (§11.1). An `import` removed by a false predicate loads nothing, and the file that it names need not exist for that target. Two imports of the same name under mutually exclusive predicates are valid.
- A program is compiled as one unit. Generics are monomorphized across modules, and declarations that are never used may be omitted from the output with no observable effect, because no module runs code.
- The entry function needs no `export`.
