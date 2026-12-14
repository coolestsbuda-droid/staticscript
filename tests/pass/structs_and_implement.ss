// test: compile-pass
// spec: §4.3, §4.4
// Structs are plain data; methods and interfaces come from `implement`.

struct Dimensions {
  width: uint32;
  height: uint32;
}

interface Measurable { readonly area(): uint32; }
interface HasZero { static zero(): Self; }

implement Measurable for Dimensions {
  readonly area(): uint32 { return this.width * this.height; }
}

implement Dimensions {
  static square(side: uint32): Dimensions { return Dimensions { width: side, height: side }; }
  grow(amount: uint32): void { this.width += amount; this.height += amount; }
}

implement HasZero for uint32 { static zero(): uint32 { return 0U; } }

function makeZero<T: HasZero>(): T { return T::zero(); }

function main(): int32 {
  var window: Dimensions = Dimensions::square(100U);
  window.grow(10U);
  let snapshot: Dimensions = window;          // bitwise copy; window stays valid
  let area: uint32 = window.area();
  let zero: uint32 = makeZero<uint32>();
  let direct: uint32 = uint32::zero();
  if (area == 12100 && snapshot.width == 110) { return 0; }
  return 1;
}
