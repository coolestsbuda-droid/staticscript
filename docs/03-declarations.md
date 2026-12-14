# StaticScript Language Specification: Functions, Statements and Type Declarations

**Version 0.0** · This file contains §3 and §4.

---

## 3. Functions

```ts
function add(left: int32, right: int32): int32 { return left + right; }
```

- Functions are declared at module level, as class methods, or in `implement` blocks (§4.3, §4.4). Functions do not capture variables of an enclosing scope.
- **Overloading** by parameter types is permitted. Resolution compares the candidates argument by argument.
  - An argument that is not an integer shall match its parameter exactly, or the candidate is not viable.
  - An integer argument either has the parameter's type exactly, which is the best match, or widens to it (§2.1), and a widening to a narrower type is a better match than a widening to a wider one. For an `int8` argument, `int16` is better than `int32`, which is better than `int64`. An integer that would need a conversion other than widening makes the candidate not viable.
  - One candidate is better than another when it matches at least as well for every argument and better for at least one. The call selects the viable candidate that is better than every other viable candidate. If no candidate is viable, or no single candidate is best, the call is an error.
  - A bare number is a valid argument. It has its default type (§2.1), so `add(5, 6)` passes two `int32` values and `add(5U, 6U)` two `uint32` values. The type of an argument is never taken from the other arguments or from the parameter.
- **Overloads need not stack.** A function that takes `int64` accepts every narrower signed type, and one that takes `uint64` accepts every narrower unsigned type, so a single overload at the widest type is enough. Overloads at narrower widths may be added for different behavior, and the narrowest viable one is selected. The pointer-width types never widen (§2.1), so `intsize`, `uintsize`, `intptr` and `uintptr` need overloads of their own. Adding a narrower overload later can change which function a call with a narrower argument selects. A call whose arguments match an overload exactly never changes.

```ts
function put(value: int32): void { }
function put(value: int64): void { }
function mix(first: int32, second: int64): void { }
function mix(first: int64, second: int32): void { }

function overloads(): void {
  let tiny: int8 = 1;
  let word: int32 = 2;
  let large: int64 = 3;
  let flag: uint8 = 4;
  put(word);            // int32: exact
  put(large);           // int64: exact
  put(tiny);            // int32: int8 widens to int32, which is nearer than int64
  put(5);               // int32: the literal is an int32
  put(flag);            // error: uint8 widens only to unsigned types, and both overloads are signed
  mix(word, large);     // ok: the first overload matches exactly
  mix(tiny, tiny);      // error: ambiguous; each overload is better for one of the arguments
}
```

- A function name is a first-class value of function-pointer type. No `&` is written.

```ts
let operation: *function(int32, int32): int32 = add;
let result: int32 = operation(1, 2);
```

- **Parameter passing.**
  - A parameter `value: T` is copied if `T` is `Plain` and moved otherwise (§4.8).
  - Parameters `view: &readonly T` and `target: &T` borrow. The call site writes `&readonly variable` or `&variable`, matching the parameter type. Overloads match exactly, so selecting an overload that takes `&readonly T` requires the argument `&readonly variable`.
  - Method receivers are implicit. `this` has type `&T` and is mutable, unless the method is marked `readonly`, in which case `this` has type `&readonly T`.
- **Homogeneous varargs.** In `function sum(values: ...int32): int32`, the parameter `values` has type `readonly [int32]` and is built by the caller on its stack. All elements have one type. Generics are permitted: `...T`.
- **`function main`.**
  - The permitted signatures are `function main(): int32` and `function main(arguments: readonly [string]): int32`. The result type `void` is also accepted.
  - The top level of a module contains declarations only: `import`, re-exports (`export { ... } from "..."`), `static`, `const`, `function`, `class`, `struct`, `opaque`, `enum`, `interface`, `implement`, `type`, `extern` and `global_asm`. Most of these can be marked `export` (§13.2.1). `main` needs no `export`. It contains no executable statements and no static initializers with side effects. Top-level declarations may therefore be referenced in any order, and no initialization order exists.
  - Under `#![no_std]` the entry point is the function named by `#[entry]`.

### 3.1 Statements and control flow

The statements are `let`, `var` and `const` declarations, expression statements, blocks, `if`, `while`, `do`/`while`, `for`, `for ... of`, `switch`, `return`, `break`, `continue`, `throw`, `try`/`catch`, `delete` and `unsafe`.

- **Conditions have type `bool`.** `if (count)` with an integer or a pointer is an error. Every body is a braced block.
- **Assignment is a statement.** `target = value;` and `total += 1;` have no value, so `a = b = 0;` and `if (a = b)` are errors. Incrementing is written `index += 1;`, and the literal takes the type of `index` (§2.1).
- **`while (condition) { body }`** evaluates `condition` before every iteration.
- **`do { body } while (condition);`** executes the body once and then evaluates the condition. Locals of the body are not visible in `condition`.
- **`for (init; condition; step) { body }`** has the following form.
  - `init` is empty, one `var` declaration (the type is mandatory) or one assignment statement. A `let` declaration is an error, because an immutable counter cannot be stepped.
  - `condition` is empty (meaning `true`) or an expression of type `bool`. `step` is empty, one assignment statement or one call.
  - A variable declared in `init` is scoped to the loop and is one binding for the entire loop, not one binding per iteration.
  - `init` holds at most one declaration and `step` at most one statement. A loop that needs more uses `while`.
  - The loop is defined by the following expansion, in which `continue` transfers control to `step`:

```ts
{
  init;
  while (condition) {
    body          // continue: go to step
    step;
  }
}
```

- **`for (let item: T of source) { body }`** is described in §4.7. It is the loop form for arrays, slices, `string` and `Iterable` types.
- **`break`** leaves the innermost loop or `switch`. **`continue`** proceeds to the next iteration of the innermost loop. To leave two nested loops, the inner loop is moved into a function that returns.
- **Every exit runs destructors** of the locals in scope, in reverse order of declaration (§4.1). This includes `break`, `continue`, `return` and `throw`.
- **Moves in loops.** Moving, from inside a loop body, a variable declared outside the loop is an error unless the variable is assigned again on every path before the next iteration. This is the ordinary move check (§5). It prevents a loop from executing `delete` twice on the same `own` value.
- **Reaching the end of a function.** A function that returns a value shall not reach its closing brace. A `while (true)` or `for (;;)` without a `break` never completes normally, so the code after it is unreachable and the function needs no final `return`.
- **`switch`** does not fall through: after the statements of the matching `case`, the `switch` ends. Stacked labels (`case 1: case 2: ...` with no statements between them) share one body. A `switch` over an enumeration lists every member or has a `default`. Any other scrutinee requires a `default`. Label typing is described in §2.1.

```ts
function sumOf(values: readonly [int32]): int32 {
  var total: int32 = 0;
  for (var index: uintsize = 0; index < values.length; index += 1) {   // 0 and 1 take the type of index
    total += values[index];
  }
  return total;
}

function drain(stack: &Stack<int32>): int32 {
  var total: int32 = 0;
  while (true) {
    let value: int32 = stack.pop() ?? break;       // break on the right of ?? (§2.6)
    total += value;
  }
  return total;
}

function illFormedStatements(count: int32, left: int32, right: int32): void {
  while (count) { }                                                // error: count is not a bool
  for (let index: uintsize = 0; index < 4; index += 1) { }    // error: a let counter cannot be stepped; use var
  if (left = right) { }                                            // error: assignment is a statement
}
```

---

## 4. Classes, structs, interfaces and generics

```ts
interface Shape { readonly area(): float32; }       // methods, static methods and consts only; no fields

class Circle implements Shape {
  private radius: float32;
  constructor(radius: float32) { this.radius = radius; }
  readonly area(): float32 { return 3.14159F * this.radius * this.radius; }
}

class Rectangle implements Shape {
  private width: float32;
  private height: float32;
  constructor(width: float32, height: float32) { this.width = width; this.height = height; }
  readonly area(): float32 { return this.width * this.height; }
}
```

- **Single inheritance.** A class is declared `class Derived extends Base implements First, Second`.
  - A derived class that redefines a base method shall mark it `override`.
  - Assigning a derived-class value to a variable of the base-class type is an error.
- **Static dispatch is the default.** Interfaces are compile-time contracts, and generics are monomorphized.
- **Dynamic dispatch is requested** with the `dynamic` type modifier: `&readonly dynamic Shape`, `&dynamic Shape`, `own dynamic Shape`.
  - The conversion is written explicitly.
  - A dynamic call through a base class type reaches the override. A call through a plain `&Base` does not.

```ts
function areaOf<T: Shape>(shape: &readonly T): float32 { return shape.area(); }            // static, monomorphized
function areaOf(shape: &readonly dynamic Shape): float32 { return shape.area(); }          // dynamic, vtable call

function compare(): void {
  let circle: Circle = Circle(2.0F);
  let staticArea: float32 = areaOf<Circle>(&readonly circle);       // exact match: static version
  let dynamicArea: float32 = areaOf(&readonly dynamic circle);      // explicit: dynamic version
}
```

- **Generics** accept constraints (`<T: Shape>`) and are monomorphized without boxing. In addition to types, a generic accepts `const` parameters of type `uintsize` (§4.5).
- **A class is always move-only, and a struct is always copied.** Assignment of a class value moves it, the source is dead afterwards, and flow analysis verifies this. Explicit duplication uses the `Clone` interface. A type that is copied by assignment is declared as a `struct` (§4.4).
- **Built-in interfaces** are those the compiler recognizes by identity (§4.8). `Plain`, `Zeroable` and `Send` are markers derived by the compiler and implemented by no program. `Iterable`, `IterableRef` and `Clone` are implemented by classes only.
- **Visibility.** The modifiers are `public` (the default), `private` (the declaring class only) and `protected` (the declaring class and its subclasses, reached through `this` or through a value of the subclass's own type, never through a base-typed value). `protected` allows a base class to keep state and overridable hooks out of its public interface.
- **Fields** are mutable unless declared `readonly`, as in `readonly identifier: uint32;`. A `readonly` field is written once, in the constructor. Writing any field also requires a mutable path to the object, so writing is an error through a `&readonly T`, inside a `readonly` method, or on a `let` binding.
- **Class layout is unspecified.** The compiler may reorder fields and add hidden state. A class cannot cross the FFI boundary. Data with a fixed C layout uses a `struct` (§4.4).

### 4.1 Construction and destruction (RAII)

```ts
let stack: Stack<int32> = Stack<int32>(16US);               // stack allocated; destroyed at the end of its scope
let heapStack: own Stack<int32> = new Stack<int32>(16US);   // heap allocated; released by delete
delete heapStack;
```

- **`constructor(...)`.** Every field shall be definitely initialized before the end of the constructor, and `super(...)` is the first statement. The constructor is the only place in which a `readonly` field can be written.
- **`destructor()`.**
  - It takes no parameters, cannot throw and cannot be called directly.
  - It runs at the end of scope for stack objects, in reverse order of declaration.
  - It runs at `delete` for heap objects.
  - After it completes, the fields are destroyed in reverse order, followed by the base class.
  - It also runs for values dropped by assignment and on every early exit (`return`, `break`, `throw`).
- `new T(...)` yields `own T`.
- `new T[count]` yields `own [T]`, zero-initialized, and requires `T: Zeroable` (§2.7.8).
- `delete value` runs the destructor and releases the memory. For `own [T]` it destroys every element. Applied to a `?own T` it releases the value, or does nothing if the value is `null` (§5, Rule 1).
- `new` calls the `#[global_allocator]` (§11), which is a `static` whose type implements `core::Allocator`. If no such `static` exists (for example under `no_std`), `new` is an error.
- **`new` never returns null and never reports failure; it panics.** If the allocator has no memory, or if `count * @sizeOf<T>()` overflows in `new T[count]`, `new` calls the panic handler (§7.1) with the reason `AllocationFailed`. No unwinding occurs and no destructor runs. The allocation happens before the constructor starts, so no partially constructed object exists.
- **Placement form.** `new(allocator) T(...)`, where `allocator` is any `&dynamic Allocator`. `delete(allocator) value` releases through the same allocator. The panic rule is the same.
- A program that must survive memory exhaustion calls the allocator directly. `allocate` returns `null` instead of panicking, and the fallible operations of `alloc` containers are built on it:

```ts
interface Allocator {
  allocate(size: uintsize, alignment: uintsize): ?*uint8;                  // null: out of memory
  deallocate(pointer: *uint8, size: uintsize, alignment: uintsize): void;
}
```

### 4.2 Static members

`static` may be applied to **module-level variables** (§2.5), **class fields**, **class methods** and **method declarations in interfaces**. It shall not be applied to functions or local variables. A compile-time constant is declared `const` (§4.5).

#### The `.` and `::` rule

Two operators qualify a name, and the left side decides which one is used.

- **`::`** when the left side is a **type, interface or crate**: enumeration variants, static methods, static fields, class `const`s and the items of a crate.
- **`.`** when the left side is a **value**: fields, methods and the members `.length`, `.items` and `.slice` of arrays and slices.

The left side of `::` is looked up only among types, interfaces and crates, never among variables, so a local variable named `Color` cannot change what `Color::Green` means. `::` applied to a value and `.` applied to a type are errors.

```ts
enum Color { Red, Green }

let color: Color = Color::Red;                                        // enum: ::
let stack: own Stack<int32> = Stack<int32>::create();       // static call on a generic type: ::
let limit: uintsize = Stack<int32>::DEFAULT_CAPACITY;       // class const: ::
let accepted: bool = stack.push(1);                                 // method on a value: .
let zero: uint32 = uint32::zero();                        // static call on a primitive type: ::
let nothing: ?int32 = core::convert<int32>(3.5F);            // item of a crate: ::
```

- Generic arguments follow the name they apply to, with no extra `::`: `Stack<int32>::create()` for a type, and `Thread::spawn<Job>(run, job)` or `areaOf<RoundShape>(&readonly disc)` for a function.
- `Color::Green` and `Stack<int32>::create()` are single names for the parser, so they are valid wherever an expression is.

```ts
class Stack<T: Zeroable> {
  const DEFAULT_CAPACITY: uintsize = 8;                          // class-level const: inlined, no address (§4.5)
  static created: uint32 = 0U;                                 // mutable static field: accessed only in unsafe

  static create(): own Stack<T> {                                     // static method
    return new Stack<T>(Stack<T>::DEFAULT_CAPACITY);
  }
}

class Logger {
  const MAX_LINE_LENGTH: uintsize = 256;                         // inlined, no address
  static readonly CHANNEL_NAME: string = "log";                       // one copy, has an address
  static droppedLines: int32 = 0;                                // mutable static: accessible only in unsafe
}

let stack: own Stack<int32> = Stack<int32>::create();
```

- **Static field.** `static name: Type = initializer;`. There is one copy per class, and one per instantiation for generic classes, so `Stack<int32>::created` and `Stack<int64>::created` are distinct. A static field has no per-object storage.
  - It is mutable unless declared `static readonly`, as with an instance field. A `static readonly` field may be read from any code.
  - The initializer shall be a constant expression, so no code runs at startup.
  - The type shall have no destructor, because no code runs at program exit.
- **Mutable static field** (without `readonly`). This is global mutable state and follows the rule for a module-level `static` (§2.5): it can be accessed only in `unsafe`, unless it is marked `#[thread_local]`. In the example above, neither `created` nor `droppedLines` is usable from safe code. A shared counter such as `created` is updated with an atomic intrinsic (§10).
- **Static method.** It has no `this`. It is an ordinary function with a qualified name. It is never dispatched dynamically, `override` does not apply to it, and `readonly` on a static method is an error because there is no receiver.
- Visibility applies as usual: `private static counter`, `private static readonly LIMIT`.
- The name of a derived class finds a static member of a base class, unless the derived class declares a member of the same name.
- Interfaces may declare static methods but not static fields.

#### Static methods in interfaces

An interface can require implementers to provide a static method. This is a compile-time contract only. Because generics are monomorphized, `T::name()` becomes a direct call.

```ts
interface HasDefault { static makeDefault(): Self; }

class Vector2 implements HasDefault {
  x: float32;
  y: float32;
  constructor(x: float32, y: float32) { this.x = x; this.y = y; }
  static makeDefault(): Vector2 { return Vector2(0.0F, 0.0F); }
}

function createDefault<T: HasDefault>(): T { return T::makeDefault(); }

let origin: Vector2 = createDefault<Vector2>();
```

- An interface static method is a signature only. It has no body and no default implementation.
- `Self` names the implementing type. It is valid only inside an interface declaration or an `implement` block (§4.3).
- A class satisfies the requirement with a `static` method of the same name and parameters, in which `Self` is replaced by the class. The method is found by the normal static lookup: declared in the class or inherited from a base.
- On a type parameter `T: I`, the expression `T::name(...)` calls the static method of the type with which `T` is instantiated. It is resolved at monomorphization and is always a direct call.
- `I::name()` on the interface itself is an error, because there is no type on which to resolve it.
- An interface with static methods cannot be used behind `dynamic`: `&dynamic I`, `&readonly dynamic I` and `own dynamic I` are errors, because a static method has no receiver and therefore no vtable slot.
- Non-class types implement interfaces with `implement` (§4.3).

### 4.3 Interfaces for non-class types: `implement`

A class lists the interfaces it satisfies with `implements`. Primitives, enumerations, `string`, slices and the other non-class types have no declaration that can carry `implements`, and a struct cannot contain methods. They use a separate `implement` block. An `implement` block cannot target a class.

```ts
interface HasZero { static zero(): Self; }       // distinct from the compiler-derived Zeroable
interface Display { readonly show(output: &dynamic Writer): void; }

implement HasZero for uint32 { static zero(): uint32 { return 0U; } }
implement HasZero for string       { static zero(): string { return ""; } }
implement<T> HasZero for [T]       { static zero(): [T] { return core::emptySlice<T>(); } }

implement<T: Display> Display for [T] {          // applies only to [T] where T is Display
  readonly show(output: &dynamic Writer): void { /* uses this.length and this[index].show(output) */ }
}

function makeZero<T: HasZero>(): T { return T::zero(); }

function demonstrate(): void {
  let count: uint32 = makeZero<uint32>();     // 0
  let emptyText: string = makeZero<string>();             // ""
  let direct: uint32 = uint32::zero();         // static call on a concrete type
}
```

- **Form.** `implement I for T { members }`. Generic parameters follow `implement` and use the constraint syntax of functions: `implement<T, U: C> I for ...`.
- **Permitted targets.** Primitives, enumerations, `string`, `[T]`, `readonly [T]`, `*T`, `?T`, structs (§4.4) and fixed arrays `T[N]`, written `implement<T, const N: uintsize> I for T[N]` (§4.5). Classes (which use `implements`), `&T`, `&readonly T`, `own T`, `dynamic` types and function pointers are not permitted targets.
- **Body.** The body contains every method and static method that `I` declares, with the declared signature. `Self` denotes the implemented type and may be used in the body. The block contains nothing else: no fields and no additional methods. The only other form of `implement` is the inherent block of a struct (§4.4).
- **`this`** is the value on which the method is called. It is mutable unless the method is `readonly`. For a slice, `this.length` and `this[index]` are available.
- **Conditions.** `implement<T: Display> Display for [T]` makes `[X]` a `Display` only if `X` is. The check occurs where the constraint is used: calling `show` on a `[Foo]` is an error at that call if `Foo` is not `Display`.
- **Calling.** `value.show(output)` on a value and `T::zero()` on a type parameter. The interface shall be in scope (§13.2.5). If two interfaces in scope give a type an instance method of the same name, `value.name()` is ambiguous and is an error. The interface is then named, and the receiver is written as the first argument: `Display::show(&readonly value, output)`. The receiver is `&T`, or `&readonly T` for a `readonly` method.
- **Static calls on a concrete type** are written with `::`.
  - A type consisting of a single name is written without parentheses: `uint32::zero()`, `float64::zero()`, `string::zero()`, `Stack<int32>::create()`. Every primitive type is a single name.
  - Any other type is written in parentheses: `([int32])::zero()`, `(?int32)::zero()`, `(*int32)::zero()`, `(int32[4])::zero()`. A `::` after the closing parenthesis means that the parentheses hold a type. Inside them the compiler parses a type and never an expression, so a pointer type needs no alias.
  - A single-name type in parentheses, as in `(uint32)::zero()`, is an error, so each call has one spelling.
  - A call on a concrete type searches every interface in scope that the type implements (§13.2.5). If two interfaces give the type a static method with the same name and parameters, the call is ambiguous and is an error. Inside a generic, only the interfaces in the constraints of `T` are searched, so `T::zero()` cannot be ambiguous.
- **No ranking, no overlap.** For a concrete type and an interface, at most one `implement` may match, as with overloads. `implement<T> HasZero for [T]` and `implement HasZero for [uint8]` overlap even though one is more specific, so the pair is an error. Constraints on `T` do not make two implementations disjoint.
- **No blanket implementations.** The implemented type shall not be a bare type parameter, so `implement<T> I for T` is an error.
- **Coherence.** At most one `implement` exists per interface and type in the whole program. An `implement` shall appear in the crate that declares the interface, or in a crate that declares a type it mentions. `implement HasZero for uint32` is therefore permitted in the crate that declares `HasZero`, and `Display for uint32` belongs to the crate that declares `Display`.
- **Built-in interfaces** (§4.8) cannot be named in an `implement` block. The markers are derived by the compiler, and `Iterable`, `IterableRef` and `Clone` are implemented by classes only. `implement Plain for int32`, `implement Send for Dimensions` and `implement Clone for string` are errors.
- **Dynamic dispatch.** `&value as &dynamic I` is valid for a non-class `value` in the same way as for a class, provided that `I` has no static methods.

### 4.4 Structs

A `struct` is plain old data: a fixed list of named fields, copied bit for bit. It is a distinct kind of type and not a restricted class.

```ts
struct Dimensions {
  width: uint32;
  height: uint32;
}

function makeWindow(): Dimensions {
  let window: Dimensions = Dimensions { width: 800, height: 600 };
  return window;
}
```

Associative containers with run-time keys, such as `HashMap<K, V>`, are provided by `alloc` and allocate on the heap.

| | `class` | `struct` |
|---|---|---|
| Assignment | always moves | always a bitwise copy |
| Inheritance | single | not permitted |
| Visibility | `public`, `private`, `protected` | none; every field is public |
| Methods | in the body | none in the body; added with `implement` |
| Constructor, destructor | yes | no |
| Layout | unspecified | C layout |
| FFI | never | yes, if every field can cross |

Rules:

- **Fields** are written `name: Type;`. Every field type shall be `Plain` (§4.8): numbers, `bool`, `char`, enumerations, `string`, `*T`, function pointers, `?T` of these, other structs, and fixed arrays of these. A field of type `own T`, a class, a reference or a slice is an error (§5, Rule 2). A field carries no `readonly`, `private` or `protected` modifier. Mutability derives from the binding: `let` is read-only, and `var` and `&T` are mutable.
- **Literal.** `Dimensions { width: 800, height: 600 }` names every field exactly once, in any order, and is evaluated in the order written. Fields have no defaults, and no spread form exists. An unsuffixed number takes the type of the field (§2.1). `new Dimensions { ... }` builds a struct on the heap and yields `own Dimensions`. `delete` only releases it, because there is no destructor to run.
- **Copy.** `let copy: Dimensions = original;` copies, and `original` remains valid. A struct is always `Plain`. It is `Zeroable` if every field is `Zeroable`, and `Send` if every field is `Send`. A struct cannot declare a destructor, so `new Dimensions[count]` is valid when all fields are `Zeroable`.
- **Layout is C layout.** Fields are placed in declaration order, each at its natural alignment, and the size is rounded up to the alignment of the struct. `#[packed]` and `#[align(N)]` adjust the layout. A struct is C-compatible by construction, and `@offsetOf` on a struct is guaranteed (§12.1).
- **FFI.** A struct crosses the boundary by value or behind a pointer when every field can cross (§8). A struct with a `string` field is valid but cannot be passed to C.
- **Generics.** `struct Pair<T: Plain> { first: T; second: T; }` and `struct Buffer<const CAPACITY: uintsize> { data: uint8[CAPACITY]; }`.

**Methods and interfaces** are added with `implement`:

```ts
interface Measurable { readonly area(): uint32; }

implement Measurable for Dimensions {                // interface implementation, as in §4.3
  readonly area(): uint32 { return this.width * this.height; }
}

implement Dimensions {                               // inherent block: no interface; structs only
  static square(side: uint32): Dimensions { return Dimensions { width: side, height: side }; }
  grow(amount: uint32): void { this.width += amount; this.height += amount; }
}

function useDimensions(): void {
  var window: Dimensions = Dimensions::square(100U);
  window.grow(10U);
  let area: uint32 = window.area();
}
```

- `implement I for S { ... }` follows §4.3 in full. The conditions, the coherence rule and the no-overlap rule are the same.
- `implement S { ... }` (without `for`) holds methods and static methods of a struct, with no interface. It shall appear in the crate that declares `S`, may appear more than once and cannot hold fields. It is not a contract and cannot be used as a generic constraint. A name declared both in an inherent block and in an interface implemented for the same struct is an error.
- `this` has type `&S` and is mutable, unless the method is `readonly`.

### 4.5 `const` in classes and generics

**Class-level `const`.** A `const` in a class body belongs to the namespace of the class and is reached through the class name with `::` (`Geometry::PI`). It is inlined and has no address.

```ts
class Geometry {
  const PI: float32 = 3.14;
}

function circumference(radius: float32): float32 {
  return 2.0 * Geometry::PI * radius;             // 2.0 takes the type of Geometry::PI
}
```

- It is equivalent to a module-level `const`, except that the name belongs to the class. It has no per-object storage, so `this.PI` is an error.
- It is not a `static`. A `static readonly` field has one copy and an address, so `&readonly Logger::CHANNEL_NAME` is valid. A `const` has neither, so `&Geometry::PI` is an error.
- The type is a scalar (§2.5). The initializer is a constant expression and may use `@sizeOf<T>()` and the `const` parameters of the class.
- `private const` and `protected const` apply as usual. The name of a derived class finds a `const` of a base class, unless the derived class declares one of the same name. Each instantiation of a generic class has its own.

**Generic-level `const`.** A generic accepts a compile-time `uintsize` in addition to its type parameters.

```ts
function arrayByteSize<T, const COUNT: uintsize>(): uintsize {
  return @sizeOf<T>() * COUNT;
}

let byteSize: uintsize = arrayByteSize<int32, 4>();
```

- A `const` parameter has type `uintsize`, always written out. `COUNT` is a compile-time value inside the body: inlined and without an address.
- `COUNT` may be used wherever a constant expression is permitted: in `T[COUNT]`, in `case` labels and as an argument to another generic.
- The argument is a literal, a `const` or a constant expression. It takes its type from the parameter, so `arrayByteSize<int32, 4>()` needs no suffix and `4US` is also valid. `4I` is an error.
- As with type arguments, `const` arguments are always written and never inferred.
- Each distinct value is a separate instantiation, as with types: `arrayByteSize<int32, 4>` and `arrayByteSize<int32, 8>` are different functions.
- Type and `const` parameters may be mixed in any order on functions, classes, structs and `implement` blocks: `class Ring<T: Zeroable, const CAPACITY: uintsize>`.

```ts
implement<T: Display, const COUNT: uintsize> Display for T[COUNT] {
  readonly show(output: &dynamic Writer): void { /* ... */ }
}
```

### 4.6 Opaque types

`opaque Name;` declares a type whose layout is unknown to StaticScript, such as a C handle. It has a name and nothing else, so the only value that can be held is a pointer to it.

```ts
opaque File;
```

*Rationale.* Each `opaque` name is a distinct type, so a `*File` cannot be passed where any other `*T` is expected. The handle is typed, and unrelated functions cannot receive it by accident:

```ts
// With opaque: the handle can be passed only where a *File is expected.
extern "C" function fopen(path: *char, mode: *char): ?*File;

// Without opaque: the handle is plain bytes and could be passed to memcpy or any other byte function.
extern "C" function fopen(path: *char, mode: *char): ?*char;
```

The only conversion to another pointer type is an explicit `@ptrCast`, which is visible in the source.

- An opaque type has no size and no alignment, so `@sizeOf<File>()` and `@alignOf<File>()` are errors.
- It exists only behind a pointer, as `*File`. It shall not be a local, a field, an array element, a by-value parameter or return type, or a generic argument (because the generic might use it by value).
- It cannot be constructed, copied, allocated with `new` or released with `delete`, and it has no fields, methods or `implement` block. It is not `Plain`, `Zeroable` or `Send`. (`*File` is a raw pointer and is therefore `Plain` and `Send`, as any `*T` is.)
- Dereferencing a `*File` is an error even in `unsafe`, because there is nothing to read. A pointer of this type is created and consumed only by the C functions that know the type, and `@ptrCast` can reinterpret it.
- `*File` is never null. `?*File` is a handle that may be absent. Both are FFI-compatible (§8).

### 4.7 Iteration: `Iterable<T>`

`for (let item: T of source)` applies directly to arrays, slices and `string`. Any other source shall be a **class** that implements one of two built-in interfaces declared in `core` (§4.8). The by-value interface is:

```ts
interface Iterable<T> {
  readonly iterate(cursor: &uintsize): ?T;     // null means the iteration is complete
}
```

The container advances the cursor and the loop holds the position, so no iterator object needs to hold a view of the container (§5, Rule 2).

```ts
class String implements Iterable<uint32> {                  // alloc::String: valid UTF-8 by construction
  readonly iterate(cursor: &uintsize): ?uint32 {      // yields code points
    if (cursor >= this.length) { return null; }
    let current: uint32 = this.at(cursor);
    cursor = this.next(cursor);
    return current;
  }
}
```

For such a source, `for (let codePoint: uint32 of text) { body }` has the following meaning:

```ts
var position: uintsize = 0US;                 // hidden; the body cannot name it
while (true) {
  let item: ?uint32 = text.iterate(&position);
  if (item == null) { break; }
  let codePoint: uint32 = item!;
  // body
}
```

- `source` is evaluated once and remains borrowed as `&readonly` for the whole loop, so the body cannot modify, move or `delete` it.
- `break`, `continue`, `return` and `try` work as in any loop.
- The call is static: no allocation occurs, no function pointer is used, and the call can be inlined.
- The type of the loop variable shall be exactly `T`. A type may implement `Iterable` only once, so `T` is never ambiguous.
- Only a class can implement `Iterable`, using `implements`. `implement Iterable<T> for ...` is an error for every other type (§4.3, §4.8). A type that is iterable, such as a `Range`, is written as a class. Classes are ordinary stack values and need no heap.
- The cursor starts at `0`, and its meaning belongs to the implementer: a byte offset, an index or a slot number. `iterate` is an ordinary method that any code can call, so it shall remain safe for every cursor value. Panicking is safe.
- `Iterable<T>` returns items by value, so `T` shall be `Plain`.

**Iterating by reference: `IterableRef<T>`.** For move-only elements (classes, `own`), a class implements the second form, which returns a borrow of the element:

```ts
interface IterableRef<T> {
  readonly iterateRef(cursor: &uintsize): ?&readonly T from this;   // null means the iteration is complete
}
```

- The loop is `for (let item: &readonly T of source) { body }`. The type of the loop variable selects the interface: `T` selects `Iterable<T>` and `&readonly T` selects `IterableRef<T>`. A class may implement both.
- The loop has the same meaning as above, with `let item: ?&readonly T = source.iterateRef(&position);` and `let element: &readonly T = item!;`. The borrow derives from `source` (§5, Rule 3) and lives for one iteration.
- Arrays (§2.7.6) and slices support both forms directly: `for (let element: T of array)` copies (`T` is `Plain`) and `for (let element: &readonly T of array)` borrows.
- Iteration through a mutable reference is not supported. To modify elements in place, an index loop is used (§3.1).

### 4.8 Built-in interfaces

A **built-in interface** is an interface that the compiler recognizes by identity. Every other interface (`Display`, `Writer`, `Allocator`, and interfaces declared by programs) is ordinary. Built-in interfaces follow one rule: `implement ... for` is never written for them. The markers are implemented by no program, and the others are implemented by classes only, using `implements`.

| Interface | Declared in | Provided by | Meaning |
|---|---|---|---|
| `Plain` | `intrinsics` | the compiler, derived | Bitwise copy is valid and there is no destructor. Copied by `=`, by-value arguments and returns. |
| `Zeroable` | `intrinsics` | the compiler, derived | The all-zero bit pattern is valid. Implies `Plain`. |
| `Send` | `intrinsics` | the compiler, derived | Safe to move to another thread. |
| `Iterable<T>` | `core` | a class, with `implements` | `for (let item: T of source)` by value (§4.7). |
| `IterableRef<T>` | `core` | a class, with `implements` | `for (let item: &readonly T of source)` by reference (§4.7). |
| `Clone` | `core` | a class, with `implements` | `interface Clone { readonly clone(): Self; }`. Explicit duplication of a move-only class. |

- **Markers are derived and never written.** `class Worker implements Send` and `implement Plain for Dimensions` are errors.
  - `Plain`: primitives (including `char` and `bool`), enumerations, `string`, `*T` and function pointers. `?T` and `T[N]` when `T` is `Plain`. A struct whose fields are all `Plain`. Never a class, an `own` type, a reference, a slice, a `dynamic` type or an `opaque` type.
  - `Zeroable`: numbers, `bool`, `char`, an enumeration that has a member with value 0, `?T` when `T` is `Plain`, `T[N]` when `T` is `Zeroable`, and structs whose fields are all `Zeroable`. Never a pointer, `string`, class or `own` type.
  - `Send`: every `Plain` type (moving an address is safe, and using it is `unsafe`), `own T` when `T` is `Send`, `T[N]` when `T` is `Send`, and a class or struct whose fields are all `Send`, including inherited fields. References and slices are never `Send`.
  - The derivation is the only rule. A type cannot opt in or opt out.
- **Imports.** Built-in interfaces are imported like any other name: `import { Plain, Zeroable, Send } from "intrinsics";` and `import { Iterable, Clone } from "core";`. Nothing is in scope by default (§12).
- **Class-only interfaces.** Primitives, enumerations, `string`, pointers and structs are `Plain`, so `=` already copies them and `Clone` adds nothing. Arrays, slices and `string` are iterated by the compiler directly (§4.7), and a type that needs iteration is written as a class. No non-class type therefore has a reason to implement these interfaces.
