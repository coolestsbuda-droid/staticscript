// test: compile-pass
// spec: §4.1, §5
// `own` values are consumed exactly once; destructors run at end of scope.

import { Zeroable } from "intrinsics";

class Stack<T: Zeroable> {
  private storage: own [T];
  private count: uintsize;

  constructor(capacity: uintsize) {
    this.storage = new T[capacity];
    this.count = 0;
  }

  destructor() { delete this.storage; }

  push(item: T): bool {
    if (this.count == this.storage.length) { return false; }
    this.storage[this.count] = item;
    this.count += 1;
    return true;
  }
}

function consume(stack: own Stack<int32>): void { delete stack; }

function main(): int32 {
  var local: Stack<int32> = Stack<int32>(8US);   // destroyed at the end of main
  local.push(1);

  let heap: own Stack<int64> = new Stack<int64>(4US);
  delete heap;                                    // consumed by delete

  let moved: own Stack<int32> = new Stack<int32>(2US);
  consume(moved);                                 // consumed by a move into an argument

  let maybe: ?own Stack<int32> = null;
  delete maybe;                                   // a ?own value is consumed on every path

  return 0;
}
