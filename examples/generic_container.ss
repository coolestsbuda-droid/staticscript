// spec: §4.5
// Generic types are monomorphized; no boxing or type erasure is used.

struct Pair<T> {
  first: T;
  second: T;
}

implement<T> Pair<T> {
  static make(first: T, second: T): Pair<T> {
    return Pair<T> { first: first, second: second };
  }
}

function main(): int32 {
  let pair: Pair<int32> = Pair<int32>::make(10, 20);
  if (pair.first + pair.second == 30) { return 0; }
  return 1;
}

