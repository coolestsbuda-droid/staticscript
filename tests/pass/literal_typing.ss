// test: compile-pass
// spec: §2.1
// Literal typing: suffix, declared place, typed neighbor, default type.

function add(left: int32, right: int32): int32 { return left + right; }
function add(left: uint32, right: uint32): uint32 { return left + right; }
function widen(value: int64): int64 { return value; }

function literalExamples(): void {
  let big: int64 = 10000000000IL;
  let promoted: int64 = 5I;
  let small: int8 = -127;
  let flag: uint8 = 0xFF;
  let wide: int64 = 10000000000;
  let count: uintsize = 13;
  let pi: float32 = 3.14;

  let width: uint32 = 5;
  let height: uint32 = 6;
  if (width == 0) { }
  var total: uint32 = 0;
  total += 5;
  let area: uint32 = width * height + 1;
  let anchored: uint32 = 1U + 2;
  let shifted: uint32 = 1U << width;
  let bit: uint64 = 1UL << 40;

  add(5, 6);
  add(5U, 6U);
  add(0xFF, 0x10);
  add(0xFFI, 0x10I);
  add(width, height);
  widen(5);
  let folded64: int64 = 1 + 2;
  let bits: float32 = @bitCast<float32>(0x40490FDB);
  let narrowed: uint8 = 300 as uint8;
}

function zero(): int32 { return 0; }
function zeroWide(): int64 { return 0; }
function zeroUnsignedSuffixed(): uint32 { return 0U; }
function zeroByte(): uint8 { return 0 as uint8; }

function main(): int32 { return 0; }
