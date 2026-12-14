// test: compile-pass
// spec: §3
// Overloads resolve by exact match, then by the nearest widening.

function add(left: int32, right: int32): int32 { return left + right; }
function put(value: int32): void { }
function put(value: int64): void { }
function mix(first: int32, second: int64): void { }
function mix(first: int64, second: int32): void { }

function overloads(): void {
  let tiny: int8 = 1;
  let word: int32 = 2;
  let large: int64 = 3;
  put(word);            // int32: exact
  put(large);           // int64: exact
  put(tiny);            // int32: int8 widens to int32, nearer than int64
  put(5);               // int32: the literal is an int32
  mix(word, large);     // first overload matches exactly
}

function functionPointers(): void {
  let operation: *function(int32, int32): int32 = add;
  let result: int32 = operation(1, 2);
}

function main(): int32 { return 0; }
