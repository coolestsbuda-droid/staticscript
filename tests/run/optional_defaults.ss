// test: run-pass
// spec: §2.6
// expect-exit: 0
// `??` supplies a default; `T` converts to `?T`.

function resolvePort(configured: ?uint16): uint16 {
  return configured ?? 8080;
}

function main(): int32 {
  let none: ?uint16 = null;
  if (resolvePort(none) != 8080) { return 1; }

  let some: ?uint16 = 443;
  if (resolvePort(some) != 443) { return 2; }

  return 0;
}
