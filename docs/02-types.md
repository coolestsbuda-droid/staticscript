# StaticScript Language Specification: Types and Values

**Version 0.0** · This file contains §2.

---

## 2. Types

### 2.1 Primitive types

| Type | Width in bits |
|---|---|
| `int8`, `uint8` | 8 |
| `int16`, `uint16` | 16 |
| `int32`, `uint32` | 32 |
| `int64`, `uint64` | 64 |
| `intsize`, `uintsize` | pointer-sized; hold a length, a size, a count or an index |
| `intptr`, `uintptr` | pointer-sized; hold a pointer, for addresses and address arithmetic |
| `char` | 8; one byte, unsigned, same representation as `uint8`; text only, no arithmetic |
| `float32`, `float64` | 32 and 64; IEEE-754 |
| `bool` | 8; the value is 0 or 1 |
| `void` | 0 |
| `never` | 0; the result type of a function that does not return |

The name of an integer type states its signedness and its width. `intN` is a signed integer and `uintN` an unsigned integer of `N` bits, where `N` is 8, 16, 32 or 64. `intsize` and `uintsize` have the width of a pointer and are the types of lengths, sizes, counts and indices (`.length`, `@sizeOf`, array indexing). `intptr` and `uintptr` can hold a pointer and are the types of addresses and address arithmetic (`ptrToAddr`, `addrToPtr`, §12.2). The two pairs have the same width on every target that the language supports, but they are four different types, and none of them converts implicitly to or from any other integer type, including the other pair (see Conversions). The names are single words, so each can be written wherever a type is written, including before `::` (§4.3). The words `byte`, `short`, `int`, `long`, `size`, `signed`, `unsigned`, `float` and `double` do not name types. A program may declare its own aliases, for example `type Byte = uint8;`.

#### Arithmetic

- Integer arithmetic wraps. The result is defined by two's complement representation.
- Division by zero, the division `MIN / -1` and a shift by an amount greater than or equal to the operand width cause a panic (§7.1).
- Both operands of an arithmetic, bitwise or relational operator shall have the same type, or differ only by an implicit widening (see Conversions). In that case the narrower operand is widened and the result has the wider type. `int8 + int8` has type `int8` and wraps in 8 bits, `int8 + int32` has type `int32`, and `int32 + uint32`, `uintsize + uint32` and `uintsize + uintptr` are errors.

#### Conversions

There are no integer promotions. `int8 + int8` has type `int8` and wraps, and nothing is widened unless the other operand or the destination is wider. Between numeric types there is one family of implicit conversions: **widening within one signedness**.

| From | Converts implicitly to |
|---|---|
| `int8` | `int16`, `int32`, `int64` |
| `int16` | `int32`, `int64` |
| `int32` | `int64` |
| `uint8` | `uint16`, `uint32`, `uint64` |
| `uint16` | `uint32`, `uint64` |
| `uint32` | `uint64` |

- **Signedness is always kept.** A signed type converts only to a wider signed type and an unsigned type only to a wider unsigned type. `uint8` never converts to `int16` or `int32`, not even though every value would fit.
- A conversion keeps the value. A signed source is sign-extended and an unsigned source is zero-extended, as with `as`.
- **The pointer-width types never convert implicitly.** `intsize`, `uintsize`, `intptr` and `uintptr` do not convert to or from any other numeric type, and not to each other. Their width depends on the target, so an implicit conversion that is lossless on one target could lose bits on another. The conversion is written with `as`.
- There is no implicit narrowing and no implicit conversion between integers and floating point, and `float32` never converts to `float64`.
- A value undergoes at most one implicit conversion, and the conversion applies to the value itself, never to a type nested in another type. `&int8` is not a `&int32`, `[int8]` is not a `[int32]`, `?int8` is not a `?int32` and a `*function(int8): void` is not a `*function(int32): void`.
- Implicit widening applies wherever a value of type `S` is used where type `T` is expected and `S` converts to `T`: an initializer, an assignment, an argument, a returned value, a field, an array element, and the operands of a binary operator (Arithmetic). For overloads, §3 states how the candidates are ranked.

```ts
let small: int8 = -3;
let medium: int32 = small;            // ok: int8 widens to int32
let large: int64 = medium;            // ok
let back: int8 = medium;              // error: narrowing is written with as
let byte: uint8 = 200;
let signed: int32 = byte;             // error: uint8 does not convert to a signed type; write byte as int32
let unsigned: uint32 = byte;          // ok: uint8 widens to uint32
let length: uintsize = 13;
let count: uint32 = 5;
let sum: uint32 = length + count;     // error: uintsize does not convert to uint32 (or the reverse)
let cast: uint32 = (length as uint32) + count;   // ok: the conversion is visible
```

Every other numeric conversion is written with `as`:

| Conversion | Behavior |
|---|---|
| Integer to a narrower or same-width integer | Truncates (`value as uint8`). Between `intN` and `uintN` of the same width the bits are kept |
| Integer to a wider integer | Sign-extends a signed source and zero-extends an unsigned source |
| Integer to floating point | Rounds to the nearest representable value, ties to even (`count as float32`) |
| Floating point to integer | Saturates to the minimum or maximum of the target, and `NaN` becomes 0 (`ratio as int32`) |
| `float32` to `float64` | Exact |
| `float64` to `float32` | Rounds to the nearest value, ties to even; values out of range become infinity |

For the pointer-width types the width of the target decides which row applies: `length as uint32` truncates when `uintsize` is 64 bits wide, and `count as uintsize` zero-extends.

The function `core::convert<T>(value): ?T` performs a checked conversion and returns `null` if the value does not fit in `T`.

*Rationale.* Widening within one signedness cannot change a value, and the kind of extension follows from the signedness of the source, so no information is concealed. Every conversion that can change a value, that changes signedness, or that involves floating point or a pointer-width type is written with `as`. Overload resolution ranks widening conversions (§3). Because the pointer-width types have no implicit conversions, a program that compiles for one target means the same on every other.

`bool` and `char` are not numeric types. A condition shall have type `bool`, so `if (count)` with an integer `count` is an error.

The only implicit conversions in the language are the following:

- Integer widening within one signedness (above)
- `null` to any `?T`
- `T` to `?T`
- `&T` to `&readonly T`
- `[T]` to `readonly [T]`

Conversion from `?T` to `T` is never implicit (§2.6).

#### The type `char`

- A `char` is one byte: 8 bits, unsigned, with the same representation as `uint8`. It is the element of text. `string.data` is a `*char`, and a C `char *` is a `*char`.
- A `char` has no encoding and no meaning of its own. It may be an ASCII character, one byte of a UTF-8 sequence, or any other byte. It is not a code point and not a user-perceived character. Decoding is a library matter (§2.3).
- Every bit pattern is valid, so `@bitCast<char>(value)` needs no `unsafe`.
- A `char` is not numeric. Arithmetic on `char` is not defined, so `first + 1` is an error. The operators `==`, `!=`, `<`, `<=`, `>` and `>=` compare byte values, so `c >= '0' && c <= '9'` is valid, and the `switch` statement applies.
- Conversions with `as` between `char` and the integer types follow the rules for `uint8`. Arithmetic on a byte is written through that conversion: `(c as uint32) - 48`.
- A char literal such as `'A'` or `'\xFF'` has type `char` and cannot initialize a `uint8`: `let b: uint8 = 'A';` is an error. A number cannot initialize a `char` either.
- `char` crosses the FFI boundary as the C type `unsigned char` (§8).

#### Source text

- A source file is encoded in UTF-8. A file that is not valid UTF-8 is an error. A leading U+FEFF (byte order mark) is ignored.
- Comments and string literals may contain any Unicode text. Everywhere else the source is ASCII: identifiers are ASCII, and any other non-ASCII character is an error. (A char literal is limited further, because it is one byte; see below.)
- This rule is about the *file*, not about the *values* of strings. A `string` never has to be valid UTF-8 (§2.3), and the `\xHH` escape can produce any byte.

#### Literals

**Literals that never require a suffix**, because each denotes exactly one type:

| Literal | Type |
|---|---|
| `true`, `false` | `bool` |
| `'A'`, `'\xFF'` | `char` |
| `"text"` | `string` |
| `c"text"` | `*char` |
| `null` | the null type, which converts to any `?T` |

A string or char literal never has a suffix.

**Char literals.** A char literal denotes exactly one byte.

- The content is one ASCII character or one `\xHH` escape, where `HH` is two hexadecimal digits (`0-9`, `A-F`, `a-f`) with any value from `00` to `FF`.
- The other permitted escapes are `'\n'`, `'\t'`, `'\r'`, `'\0'`, `'\\'` and `'\''`.
- An empty literal is an error. So is a literal that encodes to more than one byte. The file is read as UTF-8 first, and the bytes are counted afterwards.
- A `char` is a byte, not a character (§2.1, "The type `char`"), so a non-ASCII character does not fit in one. Its bytes are written in a `string` literal, or one raw byte at a time with `\xHH`. A code point is a `uint32` (§2.3).

```ts
let letter: char = 'e';
let newline: char = '\n';
let lead: char = '\xC3';          // ok: one raw byte, the first byte of "ë"
let accented: char = 'ë';         // error: encodes to two bytes (C3 AB)
let moon: char = '🌝';            // error: encodes to four bytes
let pair: char = '\xC3\xAB';      // error: two bytes, one per escape
let empty: char = '';             // error: empty
```

**String literals.** The value of a string literal is a sequence of bytes.

- Every character written between the quotes contributes its UTF-8 encoding, exactly as it appears in the file. Every escape contributes the bytes it denotes. Nothing else contributes.
- Any Unicode text can therefore be written directly. `\xHH` can be mixed in with it, and since `\xHH` inserts any byte, a literal may hold bytes that are not valid UTF-8.
- **No validation, no normalization and no translation.** The compiler does not check, decode, normalize or reorder the bytes. A precomposed `"é"` (`C3 A9`) and a decomposed `"e\xCC\x81"` (`65 CC 81`) are different values, because the bytes differ.
- The permitted escapes are `\n`, `\t`, `\r`, `\0`, `\\`, `\"` and `\xHH`. Any other escape is an error.
- A raw line terminator, or any other raw control character (U+0000 to U+001F, except tab), inside a literal is an error. It is written as an escape.
- `.length` counts bytes, not characters.
- `c"text"` follows the same rules and is NUL-terminated.

```ts
let direct: string = "hëllo";            // 6 bytes: 68 C3 AB 6C 6C 6F
let escaped: string = "h\xC3\xABllo";    // the same 6 bytes, written as escapes
let japanese: string = "日本語";          // 9 bytes: three per character
let moon: string = "🌝";                 // 4 bytes: F0 9F 8C 9D
let broken: string = "caf\xC3";          // ok: ends in half a UTF-8 sequence
let spaced: string = "a\tb\n";
let bad: string = "\u00EB";              // error: there is no \u escape
```

**Not supported from TypeScript.** There is no `\u` or `\u{...}` escape, no template literal and no single-quoted string. Single quotes always make a char literal. Text is written directly, or as its bytes with `\xHH`.

**Number literals.** A number literal has a *form* (decimal, hexadecimal, octal, binary or floating point) and an optional *suffix*. Its type comes from the first of the following sources that applies:

1. **A suffix.**
2. **A declared place**, such as the variable it initializes.
3. **A typed neighbor**, such as the other operand of `+`.
4. **Its default type**, which depends only on its form.

**Suffixes.** A suffix directly follows the digits, is written in upper case and selects exactly one type:

| Suffix | Type | Suffix | Type |
|---|---|---|---|
| `I` | `int32` | `U` | `uint32` |
| `IL` | `int64` | `UL` | `uint64` |
| `S` | `intsize` | `US` | `uintsize` |
| `P` | `intptr` | `UP` | `uintptr` |
| `F` | `float32` | `LF` | `float64` |

- `int8`, `int16`, `uint8` and `uint16` have no suffix. A literal becomes one of these types through a declared place or a typed neighbor, and its value shall fit (below).
- `F` and `LF` are valid only on floating-point literals. The other suffixes are valid only on integer literals. `1F`, `1.0I` and `1.5U` are errors.
- A text that is not one of the ten suffixes is an error. In particular `5B`, `5L` and `3.0D` are errors: `int8` has no suffix, `int64` is `5IL`, and `float64` is `3.0LF`.

**Default types.** A literal with no suffix, no declared place and no typed neighbor has the default type of its form:

| Form | Examples | Default type |
|---|---|---|
| Decimal integer | `42`, `-5` | `int32` |
| Octal integer | `0o307` | `int32` |
| Hexadecimal integer | `0xFF`, `0x68` | `uint32` |
| Binary integer | `0b0010` | `uint32` |
| Floating point, plain or exponent | `3.14`, `1.5e-2` | `float64` |

The default depends on the form and never on the value. `3000000000` is not promoted to a wider type: it does not fit `int32` and is an error. A literal that does not fit its default type takes a suffix: `10000000000` is an error and `10000000000IL` is an `int64`.

**Fitting.** A literal fits a type when its value is representable in it.

- An integer literal fits an integer type when its value, with its sign, lies between the minimum and the maximum of the type. `-128` fits `int8` and `128` does not. `256` does not fit `uint8`, and no negative value fits an unsigned type.
- A floating-point literal fits `float32` or `float64` when, after rounding to the nearest representable value (ties to even), the result is finite, and is nonzero unless every digit of the literal is zero. `3.14` fits `float32`, rounded. `1.0e39` does not fit `float32`, and `1.0e-50` does not either, because it would become 0.
- A literal that does not fit the type it would take is an error. The compiler never moves a literal to another type to make it fit.
- An integer literal never becomes a floating-point value, and a floating-point literal never becomes an integer. `let scale: float32 = 1;` is an error, and `let scale: float32 = 1.0;` is valid.

**1. A suffix.** A suffixed literal is valid in any context and has exactly the type named by its suffix, which it shall fit. It is then an ordinary value of that type, so it converts implicitly wherever a value of that type does. `let wide: int64 = 5I;` is valid because `int32` widens to `int64`, and `let width: int32 = 5U;` is an error because `uint32` does not convert to `int32`.

**2. A declared place.** An unsuffixed literal that is the entire right-hand side of a declaration or assignment takes the type of the place, if it fits: a variable, field, element, `const`, `static`, field of a struct literal or enum member value. The literal may be negated, as in `-5`. If the place has type `?T`, the literal takes the type `T`. A `const` generic argument (§4.5) and an array dimension (§2.7.1) are declared places whose type is always `uintsize`. Here the place decides the type, so the default is not consulted: `let big: int64 = 10000000000;` is valid, and so is `let small: int8 = -127;`, but `let tooBig: int8 = 128;` is an error.

**3. A typed neighbor.** An unsuffixed literal that is an operand of a binary operator, or the right-hand side of a compound assignment, takes the type of the other operand, if it fits. A `case` label of a `switch` statement takes the type of the scrutinee.

**4. The default type.** In every other context the literal has its default type, and shall fit it. This applies to arguments, `return` values, indices, operands of `as` and `@bitCast`, C varargs, and operators whose operands are all literals. The result is an ordinary `int32`, `uint32` or `float64` value, which then converts implicitly where §2.1 permits. In particular:

- An argument is a temporary with its default type. It is neither typed by the other arguments nor by the parameter. `add(5, 6)` passes two `int32` values. `f(5)` where `f` takes a `uint32` is an error, and `f(5U)` is valid.
- A `return` value has its default type: `return 0;` in a function returning `int32` or `int64` is valid, and in a function returning `uint32` it is an error that `return 0U;` fixes.
- An index has type `uintsize` exactly, so a literal index carries the suffix `US`: `values[2US]`.
- The operand of `as` is converted from its default type: `300 as uint8` is 44. `@bitCast<float32>(0x40490FDB)` is valid, because a hexadecimal literal is a `uint32`, the size of a `float32`.

**The typed neighbor rule.**

- A *typed operand* is any expression whose type is known without an unsuffixed literal: a variable, field, element, call result, `as` expression, suffixed literal, or an expression built from these, such as `count + 1`.
- The rule applies to `+ - * / %`, `& | ^`, `== != < <= > >=` and to the compound assignments `+= -= *= /= %= &= |= ^= <<= >>=`. It also applies to the right operand of `??`, where the literal takes the type `T` of the `?T` on the left (§2.6).
- For shifts, only the shift count is typed by its neighbor. `value << 3` is valid. In `1 << amount` the left literal has no typed neighbor and takes its default type `int32`. `1U << amount` is written for `uint32`, and `1UL << amount` for `uint64`.
- Evaluation proceeds from left to right. `count + 1 + 2` is valid because `count + 1` is typed. `1 + 2 + count` is evaluated as `(1 + 2) + count`: `1 + 2` has no typed neighbor, so it is an `int32`, and the sum with `count` is valid only if `count` is a signed type (the result has the wider of the two types) and an error if `count` is unsigned. The form that types every literal from `count` is `count + 1 + 2`.
- The literal shall fit the type it takes, and it does not fall back to its default type when it does not. `flags == 300` with `flags: uint8` is an error.
- A floating-point literal takes only the type `float32` or `float64`. `ratio * 2.0` is valid and `ratio * 2` is an error.
- If the neighbor in a comparison has type `?T`, the literal takes the type `T`: `port == 0` with `port: ?int32`.
- `char`, `bool` and enumerations are not numeric. `letter == 0` is an error. A char literal or an enum member is used instead.
- **`switch` labels.** The scrutinee is typed before any label is examined. An unsuffixed label takes the type of the scrutinee, a suffixed label shall have exactly the type of the scrutinee, a label that does not fit is an error, and duplicate labels are errors. A label is a literal (optionally negated), a char literal, an enum member, or a module-level or class-level `const` of the scrutinee's type. Other expressions are not permitted as labels. A scrutinee with no type of its own, such as `switch (1 + 2)`, is an error. Numeric labels on a `char`, `bool` or enum scrutinee are errors, as with `==`.
- Arguments are not operands. If the type of `5` in `add(total, 5)` were taken from `total`, adding an overload later could silently change the function selected by existing calls.
- Contextual typing is not type inference: the type of a literal always comes from something written on the literal or next to it, or from its form.
- A constant such as `const ZERO: uint8 = 0;` may be declared to avoid repeated conversions.

```ts
function add(left: int32, right: int32): int32 { return left + right; }
function add(left: uint32, right: uint32): uint32 { return left + right; }
function widen(value: int64): int64 { return value; }

function literalExamples(): void {
  // 1. Suffix
  let big: int64 = 10000000000IL;
  let promoted: int64 = 5I;                          // ok: int32 widens to int64
  let mixedSign: int32 = 5U;                         // error: uint32 does not convert to int32

  // 2. Declared place: the literal takes the type of the place if it fits
  let small: int8 = -127;                            // int8, because it fits
  let tooBig: int8 = 128;                            // error: does not fit int8
  let flag: uint8 = 0xFF;                            // uint8
  let tooMany: uint8 = 300;                          // error: does not fit uint8
  let negative: uint8 = -1;                          // error: no negative value fits uint8
  let wide: int64 = 10000000000;                     // ok: the place is int64, and the value fits
  let count: uintsize = 13;                          // ok
  let pi: float32 = 3.14;                            // ok: fits, rounded to the nearest float32
  let overflow: float32 = 1.0e39;                    // error: does not fit float32

  // 3. Typed neighbor
  let width: uint32 = 5;
  let height: uint32 = 6;
  if (width == 0) { }                                // ok: 0 takes the type of width
  var total: uint32 = 0;
  total += 5;                                        // ok: 5 takes the type of total
  let area: uint32 = width * height + 1;             // ok: 1 takes the type of the typed operand
  let anchored: uint32 = 1U + 2;                     // ok: 2 takes the type of 1U
  let shifted: uint32 = 1U << width;                 // ok
  let mask: uint64 = 1 << 40;                        // error: 1 is an int32 here, and int32 does not convert to uint64
  let bit: uint64 = 1UL << 40;                       // ok
  let overflowing: uint8 = flag + 300;               // error: 300 does not fit uint8

  // 4. Default type
  add(5, 6);                                         // ok: two int32 values; selects the int32 overload
  add(5U, 6U);                                       // ok: selects the uint32 overload
  add(0xFF, 0x10);                                   // ok: hexadecimal literals are uint32; selects the uint32 overload
  add(0xFFI, 0x10I);                                 // ok: int32
  add(width, height);                                // ok: the variables carry the type
  add(width, 6);                                     // error: an argument is not an operand; 6 is an int32; write 6U
  widen(5);                                          // ok: int32 widens to int64
  widen(10000000000);                                // error: does not fit int32; write 10000000000IL
  let folded: uint32 = 1 + 2;                        // error: 1 + 2 is an int32, which does not convert to uint32
  let folded64: int64 = 1 + 2;                       // ok: the int32 sum widens
  let misordered: uint32 = 1 + 2 + width;            // error: (1 + 2) is an int32, width is a uint32
  let bits: float32 = @bitCast<float32>(0x40490FDB); // ok: a uint32, the same size as float32
  let narrowed: uint8 = 300 as uint8;                // ok: 300 is an int32; the conversion truncates to 44
}

function zero(): int32 { return 0; }                 // ok: the default type is int32
function zeroWide(): int64 { return 0; }             // ok: int32 widens to int64
function zeroUnsigned(): uint32 { return 0; }        // error: int32 does not convert to uint32
function zeroUnsignedSuffixed(): uint32 { return 0U; }   // ok
function zeroByte(): uint8 { return 0 as uint8; }    // ok: a returned literal has no place, so int8, int16, uint8 and uint16 are written with as
```

```ts
function describeCount(count: uint8): string {
  switch (count) {
    case 0: return "none";          // ok: 0 takes the type of count
    case 1: return "one";
    case 2U: return "two";          // error: the suffix U means uint32, which is not uint8
    case 300: return "many";        // error: 300 does not fit uint8
    case -1: return "negative";     // error: uint8 has no negative values
    default: return "other";
  }
}
```

**Integer literals**

- The forms are decimal `42`, hexadecimal `0x2A`, octal `0o52` and binary `0b101010`. The character `_` may separate digits: `1_000_000`. The suffix follows the digits directly, without `_`: `42IL`, `0xFFU`, `0b1010UL`.
- **Signedness of the default.** Decimal and octal literals default to `int32`. Hexadecimal and binary literals default to `uint32`, because they usually describe bit patterns. `0xFF` is a `uint32`, and `0xFFI` is an `int32`.
- **Suffixes never collide with hexadecimal digits.** The suffix letters are `I`, `L`, `S`, `P`, `U` and `F`. Only `F` is also a hexadecimal digit, and `F` is a floating-point suffix, which an integer literal does not take. After `0x`, every `F` is therefore a digit: `0x2AF` is 687, and every suffix of an integer works after hexadecimal digits: `0xFFU`, `0x2AIL`, `0x4000_0000UP`.
- **A negative literal is checked together with its sign.** `-128` fits an `int8` place, and `-129` does not. A hexadecimal or binary literal that is negated and has no place has the default type `uint32`, which has no negative values, so `-0xFF` is an error there. `-0xFFI` is an `int32`.
- The value of a literal is never wrapped. `0xFFFFFFFF` fits `uint32` and does not fit `int32`, so `let word: int32 = 0xFFFFFFFF;` is an error. `0xFFFFFFFF as int32` is -1.

**Floating-point literals**

- Two forms are defined: the plain form `1.0` and the exponent form `1.5e-2`. The mantissa always contains a decimal point, so `1.`, `.5` and `1e3` are errors. Both forms default to `float64`.
- `F` selects `float32` and `LF` selects `float64`, which is also the default: `3.14F` is a `float32`, and `3.14LF` is the same as `3.14`.
- Floating-point literals are written in decimal only, so `0x1F` is always the integer 31.
- `let single: float32 = 3.14;` is valid, because the value fits. `let single: float32 = 3.14LF;` is an error, because a `float64` does not convert to a `float32`.


**`null` and overloads.** `null` requires no suffix. If `null` matches more than one overload, the call is ambiguous. The program passes a typed variable or writes `null as ?&Shape`.

### 2.2 Composite and pointer types

| Syntax | Meaning | Owns memory | Storable in fields |
|---|---|---|---|
| `T` | Value, lives where declared | yes | yes |
| `T[N]` | Fixed array of `N` elements stored inline; `N` is a constant expression (§2.7) | yes | yes |
| `T[R][C]` | Multi-dimensional array: `R` elements, each a `T[C]`, stored inline in row-major order (§2.7) | yes | yes |
| `own T` | Unique owner of a heap `T` (the result of `new`) | yes | yes |
| `own [T]` | Unique owner of a heap array (`new T[count]`, §2.7.8) | yes | yes |
| `&T` | Exclusive mutable reference, never null | no | **no** |
| `&readonly T` | Shared read-only reference, never null | no | **no** |
| `[T]` | Mutable slice: a fat pointer `{data, length}` | no | **no** |
| `readonly [T]` | Read-only slice | no | **no** |
| `?T` | Optional; the only type that can hold `null` (§2.6) | as `T` | as `T` |
| `*T` | Raw pointer, never null; arithmetic permitted; dereference only in `unsafe` | no | yes |
| `*function(A): R` | Function pointer (StaticScript ABI), never null | no | yes |
| `*extern "C" function(A): R` | C function pointer, never null | no | yes |
| `&dynamic I`, `&readonly dynamic I`, `own dynamic I` | Fat pointer `{data, vtable}` | `own` only | `own` only |
| `string` | Immutable view `{data: *char, length: uintsize}` of bytes that live for the whole program; no encoding is required; not NUL-terminated; indexable with `[]`, read-only | no | **yes** |

Atomicity and volatility are not types. They are properties of an individual access and are written with the `atomic*` and `volatile*` intrinsics (§10, §12.2).

`readonly` is the only mutability keyword. It is written immediately before the thing it makes read-only: `&readonly T`, `readonly [T]`, `&readonly dynamic I`. A reference or slice without `readonly` is mutable. The same keyword marks fields (§4), methods (§3, §4) and static fields (§4.2). A mutable form converts implicitly to its `readonly` form, and the reverse conversion is not permitted. `*T` has no `readonly` form.

### 2.3 `string`

A `string` is a fat pointer to immutable bytes that live for the whole program. A string literal is stored in read-only data, and its bytes are the UTF-8 bytes of the text between the quotes, with its escapes applied (§2.1). After that the language does not interpret them: a `string` need not hold text in any encoding. The compiler reads the *source file* as UTF-8, so text written in a literal is UTF-8 by default, and nothing in the language depends on it.

- A `string` is never heap allocated and has no destructor.
- Because it refers only to static data, a `string` can be stored anywhere and returned from anywhere.
- **No invariant on the bytes.** The bytes are arbitrary. No operation validates, decodes or normalizes them, and no operation fails because of their value. Validation and decoding are library functions.
- Members:
  - `.length: uintsize` is the length in bytes.
  - `.data: *char` is never null, even when `length` is 0.
  - `.chars: readonly [char]` is the same bytes as a slice.
  - `text[offset]: char` is the byte at `offset`. It is bounds checked and panics on failure. A `string` is read-only, so `text[offset] = value` is an error.
  - `text.slice(start, end): string` takes byte offsets. It panics unless `start <= end <= length`.
  - `for (let c: char of text)` iterates over the bytes.

```ts
let word: string = "hëllo";                       // h, ë (C3 AB), l, l, o: 6 bytes
let raw: string = "Hello \xCE\xFF";               // any byte can be written with \xHH
let mixed: string = "ï\xFF";                      // text and escapes can be combined; not valid UTF-8
let moon: string = "🌝";                          // 4 bytes: F0 9F 8C 9D

let size: uintsize = word.length;            // 6: bytes, not characters
let first: char = word[0US];                      // 'h'
let lead: char = word[1US];                       // '\xC3', the first byte of ë; no question asked
let fragment: string = word.slice(1US, 3US);      // "ë", both bytes
let cut: string = word.slice(1US, 2US);           // ok: "\xC3" alone; a string need not be valid UTF-8
let outside: char = word[9US];                    // panic: out of bounds
```

- **Text is a library matter.** `core` declares `interface Utf8` and implements it for `string` and for `readonly [char]`. Every method is total: invalid input yields `false` or `null` and never a panic.

```ts
interface Utf8 {
  readonly isValidUtf8(): bool;
  readonly decodeAt(offset: uintsize): ?uint32;      // the code point that starts at offset, or null
  readonly nextOffset(offset: uintsize): ?uintsize;   // the offset after that sequence, or null
}
```

```ts
import { Utf8 } from "core";

let valid: bool = word.isValidUtf8();                // true
let invalid: bool = raw.isValidUtf8();               // false: CE FF is not valid UTF-8
let point: ?uint32 = word.decodeAt(1US);       // 0xEB, the code point of ë
let middle: ?uint32 = word.decodeAt(2US);      // null: offset 2 is inside the sequence C3 AB
let sticker: ?uint32 = moon.decodeAt(0US);     // 0x1F31D
```

- **Other encodings.** UTF-16 text is represented as `[uint16]`, and UTF-32 text or a sequence of code points as `[uint32]`. `core` converts between these representations and UTF-8 into a buffer supplied by the caller, so no conversion allocates. For example, `core::utf16ToUtf8(source: readonly [uint16], destination: [char]): uintsize throws EncodeError` has matching functions for UTF-32 and for the reverse directions. `EncodeError` reports invalid input or a destination that is too small.
- `core::validateUtf8(bytes: readonly [char]): bool` checks arbitrary bytes. It is the function behind `isValidUtf8`.
- `c"hello"` is a C-string literal of type `*char`. It is NUL-terminated and intended for FFI. It has the same type as `string.data` and as C `char *`.
- Text that must be valid UTF-8 is held by the owning class `String` in `alloc`. Its storage is private and every operation preserves validity, so it can promise what a `string` does not. It exposes a `readonly [char]` view, provides `at`, `next` and `isBoundary`, which work on code points, and implements `Iterable<uint32>` (§4.7) so that `for ... of` iterates over code points.
- Creating a `string` from arbitrary memory requires `unsafe`: the caller guarantees that the bytes live for the whole program. The bytes are not checked (§12.2).
- Formatting is performed by writing to a `Writer` interface from `std`. The caller supplies the buffer.

### 2.4 Enumerations

```ts
enum Color : uint8 { Red, Green = 5, Blue }   // the underlying type is optional; the default is int32

let favorite: Color = Color::Green;                 // an enum is a type, so ::
let ordinal: int32 = favorite as int32;     // explicit conversion
```

An enumeration is an integer type with named constants. It has no run-time object and no reverse mapping. A `switch` over an enumeration shall be exhaustive.

An enumeration is not FFI-compatible, because C enumerations have no stable representation. The underlying integer is passed instead (§8).

### 2.5 Variables, statics and constants

```ts
static requestCount: int32 = 0;                // mutable global
static readonly DEFAULT_PORT: int32 = 8080;    // immutable global
const BUFFER_SIZE: uint32 = 64;               // module-level constant

function demonstrate(): void {
  var attempts: int32 = 5;                     // mutable local
  let timeoutSeconds: int32 = 10;              // immutable local
  const LOCAL_LIMIT: uint32 = 64;             // compile-time constant, usable in T[N]
}
```

**Locals: `let` and `var`**

- `let` and `var` occur only inside function bodies, including method bodies. They do not occur at module level or in a class body.
- The type annotation is mandatory.
- `let` is deeply read-only. Through a `let` binding the program can read fields, take `&readonly` references and call `readonly` methods. `var` additionally permits `&` references and mutating methods.
- Locals are block scoped. A name is not hoisted and shall not shadow another local.
- Definite initialization is checked: every read shall be dominated by a write.
- `= uninit` skips initialization and is permitted only inside `unsafe`.

**Globals: `static`**

- A module-level `static` is the only kind of global variable. It has exactly one copy, lives for the whole program and has an address.
- The initializer shall be a constant expression, so no code runs at startup. The type shall have no destructor, because no code runs at program exit.
- `static readonly` is immutable and may be read from any code.
- A `static` without `readonly` is global mutable state. It can be accessed only in `unsafe`, unless it is marked `#[thread_local]`. The type of the variable says nothing about atomicity: a shared counter is an ordinary `static counter: int32`, and each access chooses how it is performed (§10).
- `static` shall not appear on local variables.
- `extern "C" static` imports or exports a C global (§8). `static` on class members is described in §4.2.

**Constants: `const`**

- `const NAME: T = expression;` declares a compile-time value that is inlined at every use and has no address. There is no storage, and `&NAME` is an error.
- A `const` may appear at module level, inside a function, in a class body (§4.5) and as a generic parameter (§4.5).
- The type shall be a scalar: an integer, `float32`, `float64`, `bool`, `char` or an enumeration. A value that needs an address (a `string`, a struct or an array) is declared `static readonly`.

| | `const` | `static readonly` |
|---|---|---|
| Storage and address | none; inlined | one copy; has an address |
| Types | scalars | any type without a destructor |
| `&` | error | permitted |
| Usable in `T[N]` and `case` labels | yes | no |

### 2.6 Optionals: `?T` and `null`

A value is nullable only if its type begins with `?`. The types `T`, `own T`, `&T`, `[T]`, `*T` and function pointers always hold a valid value. `null` is a value of `?T` and of no other type.

```ts
function nullability(): void {
  let handle: *File = null;                  // error: *File cannot be null
  let optionalHandle: ?*File = null;         // ok
  let borrowed: ?&readonly Circle = null;    // ok
  let count: int32 = null;              // error
  let present: ?int32 = 5;              // ok: T converts to ?T
}
```

**Extracting the value.** A `?T` cannot be used where a `T` is expected: not for field access, method calls, arithmetic, dereference or as an argument of type `T`. Two forms convert a `?T` to a `T`.

| Form | If a value is present | If `null` | Intended use |
|---|---|---|---|
| `optional ?? alternative` | the value | evaluates `alternative` | `null` is an expected case |
| `optional!` | the value | **panics** | `null` would be a defect |

**The operator `??`.** The right operand is evaluated only if the left operand is `null`. The right operand is one of the following:

| Right operand | Type of `optional ?? alternative` |
|---|---|
| a `T` (a default value) | `T` |
| another `?T` (a fallback, so `??` chains) | `?T` |
| an expression that never produces a value: `return`, `break`, `continue`, `throw`, or a call returning `never` | `T` |

```ts
function resolvePort(configured: ?uint16): uint16 {
  return configured ?? 8080;                              // 8080 takes the type uint16
}

function selectFile(primary: ?*File, backup: ?*File): void {
  let file: *File = primary ?? backup ?? return;          // chain, then leave the function
}

function requireFile(candidate: ?*File): *File {
  return candidate ?? panic("a file is required");        // panic with a custom message
}
```

- `return`, `break`, `continue` and `throw` follow their usual rules on the right of `??`. `return` requires a value that converts to the function's return type, and a returned number literal has its default type (§2.1), so `return 1` is valid in a function that returns `int32` or `int64`. Destructors run as for any other exit.
- As in TypeScript, a `??` expression mixed with `||` or `&&` requires parentheses.

**The operator `!`.**

- `optional!` is permitted in safe code. It is a checked operation: a `null` operand causes a panic (§7.1) and never undefined behavior.
- It binds as tightly as `.` and `[]`, so `node!.next` and `table![index]` are valid.
- A panic does not unwind and runs no destructors. Failures that the program expects to handle use `??`.

**Rules common to both operators**

- The left operand shall have type `?T`. Applying `??` or `!` to a plain `T` is an error, as is comparing a plain `T` with `null`, because the result is already known.
- A test does not change a type. Inside `if (node != null) { }`, `node` still has type `?T`. To obtain a `T`, the value is bound once: `let value: T = node ?? return;`.
- If `T` is move-only (such as `own U`), `??` and `!` move the value out of the operand, which is dead afterwards. A comparison with `null` moves nothing.
- `optional!` applied to a `?&T` yields a `&T` borrowed from the same source, and the exclusivity rules (§5) apply as usual.

**Representation**

- For `own T`, `&T`, `*T` and function pointers, `null` is the zero pointer. `?*T` therefore has the same size, alignment and bit pattern as `*T` and as a nullable C pointer, and carries no tag.
- Any other `?T` carries a tag, and `null` is represented by all-zero bytes.
- Only one level of optional can use the zero pointer. `??*T`, for example the result of `pop()` on a `Stack<?*File>`, carries a tag.

**`Zeroable`**

The zero bit pattern is not a valid `*T`, `&T`, `own T`, function pointer or `string`. None of these is `Zeroable`, and neither is a struct that contains one. `?T` is `Zeroable` when `T` is `Plain` (§4.8), so a zeroed array never holds an `own` value that must be consumed. A class is never `Zeroable`. A zero-initialized array of pointers is written `new ?*Node[count]`.

---

### 2.7 Arrays

An array is a fixed number of elements of one type, stored inline and contiguously, where it is declared. The length is part of the type and is known at compile time. Two related types are described separately: a heap array whose length is chosen at run time is `own [T]` (§2.7.8), and a view of any array is a slice `[T]` (§2.7.4).

```ts
let primes: uint32[4] = [2, 3, 5, 7];          // 4 elements, stored inline in the local
var board: int32[2][3] = [[1, 2, 3], [4, 5, 6]];   // 2 rows of 3
board[1US][2US] = 9;                                  // row 1, column 2
```

#### 2.7.1 Array types and dimensions

```ts
type Row = int32[3];                   // 3 int32 values
type Grid = int32[2][3];               // 2 rows, each an int32[3]
type Cube = float32[4][4][4];                 // three dimensions
```

- **Syntax.** An array type is an element type followed by one or more dimensions, each written `[N]`. The dimensions are written in indexing order, and the leftmost is the outermost, as in C. `T[R][C]` is an array of `R` elements of type `T[C]`, so `grid[row][column]` has `row < R` and `column < C`.
- **A multi-dimensional array is an array of arrays.** There is no separate construct. Every rule for `T[N]` applies at each level, and `implement<E, const N: uintsize> I for E[N]` (§4.3) already covers `T[R][C]` with `E = T[C]`.
- **Dimensions.** Each `N` is a constant expression of type `uintsize`: a literal, a `const`, a `const` generic parameter, `@sizeOf`, `@alignOf`, `@offsetOf`, or an expression built from these. An unsuffixed literal in a dimension takes the type `uintsize`, and a suffix shall be `US`, so `int32[4I]` is an error (as for `const` generic arguments, §4.5).
  - A dimension shall be at least 1. `T[0]` is an error.
  - Dimensions are always written. `T[]` is an error, and no length is inferred from an initializer.
  - If the arithmetic in a dimension, or the total size of the array, overflows `uintsize`, the program is ill-formed.
- **Element type.** The element type shall be sized. It is any type except references and slices (§5, Rule 2), `own T` and `?own T` (the linear rule would apply to every element, so the owner is wrapped in a class), `opaque` types, `dynamic` types, `void` and `never`. Classes, structs, `string`, pointers, optionals and arrays are permitted.
- **Prefix operators apply to the whole array type.** `&readonly int32[4]` is a reference to an array, `?int32[4]` is an optional array and `*int32[4]` is a pointer to an array. An array of pointers is written with parentheses: `(*int32)[4]`. `own int32[4]` is an error, because heap elements use `own [T]`.

#### 2.7.2 Array literals

```ts
let primes: uint32[4] = [2, 3, 5, 7];                 // each element takes the element type
var board: int32[2][3] = [[1, 2, 3], [4, 5, 6]];       // one nested literal per row
var samples: float32[8] = [0.0; 8];                           // repeat form: eight copies of 0.0
var blank: int32[3][3] = [[0; 3]; 3];                  // nested repeat form
let corners: Point[2] = [Point::origin(), Point { x: 1, y: 2 }];
```

- **List form.** `[e0, e1, ..., eN-1]`. The number of elements shall equal the dimension exactly. There is no zero fill and no truncation. Elements are evaluated from left to right.
- **Repeat form.** `[value; N]` evaluates `value` once and copies it `N` times. `N` is a constant expression and shall equal the dimension. `value` shall be `Plain`.
- **Typing.** An array literal has no type of its own. It takes its type from a declared place, as an unsuffixed number literal does (§2.1, source 2). Each element is in turn the right-hand side of a declared place of the element type, so unsuffixed numbers in elements take the element type. A suffixed element is an ordinary value of the type named by its suffix, which shall be the element type or widen to it (§2.1).
- **Where a literal may appear.** The entire right-hand side of a `let` or `var` declaration, of an assignment, of a `static` initializer or of a field in a struct literal, or an element of another array literal. In any other position (an argument, a `return` value, an operand) it is an error, and the literal is first bound to a typed local. This is the same reason that an unsuffixed number is not accepted there (§2.1).
- **`static` initializers.** A `static` array literal consists of constant expressions, so that no code runs at startup (§2.5). Elements of a type with a destructor are not permitted.
- **Whole-array initialization.** An array is initialized as a whole: by a literal, by the repeat form, or by copying or moving another array of the same type. Writing `a[i] = value` does not initialize an element of an uninitialized array, so `var scratch: int32[4]; scratch[0US] = 1;` is an error (definite initialization, §2.5). `= uninit` is permitted only in `unsafe`.

#### 2.7.3 Indexing

```ts
var board: int32[2][3] = [[1, 2, 3], [4, 5, 6]];
let corner: int32 = board[1US][2US];                    // 6; a literal index carries a suffix
board[0US][0US] = 7;                                         // 7 takes the element type
let lastRow: &readonly int32[3] = &readonly board[1US]; // a row is a place: borrowed, not copied
```

- `array[index]` names the element. The index has type `uintsize` exactly. A literal index is a temporary and carries a suffix (`primes[2US]`), and a variable of another integer type is converted with `as`.
- **Indexing is bounds checked.** An index `>= N` panics (§7.1). An index that is a constant expression and is `>= N` is an error at compile time.
- **An element is a place.** It can be read, assigned, borrowed (`&array[i]`, `&readonly array[i]`) and indexed again. `board[row]` has type `int32[3]` and does not copy, and `board[row][column]` has type `int32`. Mutability follows the path to the array: a `let`, a `&readonly` reference or a `readonly` method makes every element read-only, and a `var` or a `&T` makes it mutable.
- For `unsafe` unchecked indexing, §6 (item 5) applies without change.
- **Elements cannot be moved out individually.** `let taken: Circle = shapes[0US];` is an error when `Circle` is move-only, because the index is dynamic and the compiler cannot track which element is dead. Elements are assigned, borrowed or called in place. Assigning to a class element destroys the old element and moves the new value in (§4.1).

#### 2.7.4 Members

| Member | Type | Meaning |
|---|---|---|
| `.length` | `uintsize` | the outermost dimension; a constant expression |
| `.items` | `[E]`, or `readonly [E]` through a read-only path | the whole array as a slice; `E` is the element type |
| `.slice(start, end)` | `[E]`, or `readonly [E]` | elements `start..end`; panics unless `start <= end <= length` |
| `.data` | `*E` | pointer to the first element; never null |

```ts
function checksum(bytes: readonly [uint8]): uint32 { /* ... */ }

function demonstrate(): void {
  let packet: uint8[16] = [0; 16];
  let whole: uint32 = checksum(packet.items);              // the slice is written; there is no implicit conversion
  let header: uint32 = checksum(packet.slice(0US, 4US));   // bytes 0 to 3
}
```

- There is no implicit conversion from an array to a slice. A function that accepts any length takes a slice, and the caller writes `buffer.items`.
- **Slices borrow from the array.** The result of `.items` or `.slice` derives from the array, which is its only source (§5, Rule 3). While a mutable slice is live, nothing else may access the array, and while a read-only slice is live, nothing may write, move or `delete` it (§5, Rule 2).
- For `T[R][C]`, `grid.items` has type `[T[C]]` (a slice of rows) and `grid[row].items` has type `[T]`.
- **`.data`** produces a raw pointer. Creating it is safe and using it is `unsafe` (§6). It is not tracked by the exclusivity rules, as for `refToPtr` (§12.2). It is the form that is passed to C, together with a length.

#### 2.7.5 Copy, move, destruction and operators

```ts
let original: int32[3] = [1, 2, 3];
var duplicate: int32[3] = original;       // Plain: all 3 elements are copied; original stays valid
duplicate[0US] = 9;                            // original is unchanged

var shapes: Circle[2] = [Circle(1.0F), Circle(2.0F)];
var relocated: Circle[2] = shapes;             // Circle is move-only, so the array moves; shapes is dead
```

- **Plain arrays copy.** `T[N]` is `Plain` when `T` is `Plain` (§4.8), so `=`, by-value arguments and `return` copy all `N` elements bitwise, and the source remains valid. A large array is therefore best passed as `&readonly T[N]` or as a slice. The source and destination types shall be identical in every dimension: `int32[2][3]` and `int32[3][2]` are different types.
- **Arrays of move-only elements move.** When `T` is a class, `T[N]` is move-only: assignment moves the whole array, and the source is dead afterwards (§5).
- **Construction and destruction.** Elements are constructed in index order, as the literal is evaluated. They are destroyed in reverse index order at the end of the scope, on every exit, and for a nested array in reverse row-major order. An array owns no separate memory, so nothing else is released.
- **`Zeroable` and `Send`.** `T[N]` is `Zeroable` when `T` is `Zeroable`, and `Send` when `T` is `Send` (§4.8).
- **No operators.** Arrays have no `==`, no `!=`, no ordering and no arithmetic. Comparing two arrays is a loop. Indexing, member access, assignment and the literal forms are all that exist.

#### 2.7.6 Iteration

`for` loops over arrays follow §4.7 and apply to each level. An element is copied when `T` is `Plain`, and borrowed with `&readonly` otherwise. A nested array is borrowed, not copied.

```ts
function sumGrid(grid: &readonly int32[2][3]): int32 {
  var total: int32 = 0;
  for (let row: &readonly int32[3] of grid) {     // each row is borrowed
    for (let cell: int32 of row) { total += cell; }   // each cell is copied
  }
  return total;
}
```

Modification in place uses an index loop (§3.1).

#### 2.7.7 Layout and FFI

- **Layout.** Elements are contiguous and the stride is `@sizeOf<E>()`. `@sizeOf<T[N]>()` equals `N * @sizeOf<T>()`, `@alignOf<T[N]>()` equals `@alignOf<T>()`, and no padding is added between elements or after the last. A multi-dimensional array is row-major, so `grid[row][column]` is at offset `(row * C + column) * @sizeOf<T>()`. A class element has an unspecified layout, but the array is contiguous with the same stride.
- **FFI.** An array whose element type can cross (§8) can be a field of a `struct` and the type of an `extern "C" static`. It corresponds to the C array `T name[N]`, or `T name[R][C]` for two dimensions. An array **shall not be the type of a parameter or a return value** of an `extern "C"` function, because C does not pass arrays by value. A pointer `*T` (or `?*T`) together with a `uintsize` is passed instead, and `array.data` provides the pointer.

```ts
struct Packet { id: uint32; payload: uint8[8]; }   // C: struct { uint32_t id; unsigned char payload[8]; }
const GRID_BYTES: uintsize = @sizeOf<int32[2][3]>();   // 24: six elements of 4 bytes, rows 12 bytes apart

extern "C" function crc32(data: *uint8, length: uintsize): uint32;   // not an int32[N] parameter

function packetChecksum(packet: &readonly Packet): uint32 {
  unsafe { return crc32(packet.payload.data, packet.payload.length); }
}
```

#### 2.7.8 Heap arrays

- `new E[count]` yields `own [E]`. `count` has type `uintsize`, so a literal count carries a suffix: `new float32[4US]`. The array is zero-initialized and requires `E: Zeroable` (§4.1). In `new`, the bracket is the count, and `E` is everything before it, so `new ?*Node[count]` is a heap array of optional pointers.
- When `E` is itself an array type, it is written in parentheses: `new (int32[3])[count]` yields `own [int32[3]]`. Without the parentheses, `new int32[3]` is a heap array of `3` elements, with the same meaning as `new int32[3US]`.

**Not supported from TypeScript.** A StaticScript array is not a TypeScript `Array`. There is no `T[]` whose length is chosen at run time, no `push`, `pop` or `map`, no spread, and no inferred type for a bare `[1, 2, 3]`. An out-of-range index panics and never yields `undefined`. A growable array is `Vec<T>` from `alloc` (§13.1).
