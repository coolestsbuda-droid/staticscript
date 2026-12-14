// spec: §10.3, §12.2
// Unsafe intrinsics are contained inside a safe class interface.

import { atomicFetchAdd, SeqCst } from "intrinsics";

class Counter {
  private value: int32;

  static create(): Counter { return Counter { value: 0 }; }

  increment(): int32 {
    unsafe {
      return atomicFetchAdd<int32>(&this.value, 1, SeqCst);
    }
  }
}

function main(): int32 {
  var counter: Counter = Counter::create();
  if (counter.increment() != 0) { return 1; }
  if (counter.increment() != 1) { return 2; }
  return 0;
}

