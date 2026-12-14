// spec: §2.7
// Fixed arrays are inline values; Plain elements copy when iterated.

function sum(values: int32[4]): int32 {
  var total: int32 = 0;
  for (let value: int32 of values) {
    total += value;
  }
  return total;
}

function main(): int32 {
  let values: int32[4] = [1, 2, 3, 4];
  if (values.length == 4US && sum(values) == 10) { return 0; }
  return 1;
}

