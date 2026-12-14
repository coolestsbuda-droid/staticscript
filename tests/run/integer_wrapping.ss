// test: run-pass
// spec: §2.1
// expect-exit: 0
// Integer arithmetic wraps; `as` truncates, extends and saturates.

function main(): int32 {
  var small: int8 = 127;
  small += 1;                               // wraps in 8 bits to -128
  if (small != -128) { return 1; }

  let narrowed: uint8 = 300 as uint8;       // truncates: 44
  if (narrowed != 44) { return 2; }

  let negative: int32 = 0xFFFFFFFF as int32;   // the bits are kept: -1
  if (negative != -1) { return 3; }

  let saturated: int32 = 1.0e10 as int32;   // float to int saturates
  if (saturated != 2147483647) { return 4; }

  return 0;
}
