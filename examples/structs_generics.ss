// spec: §4.3-§4.5
// Structs hold data; methods and interfaces are attached with implement.

struct Rectangle {
  width: uint32;
  height: uint32;
}

interface Area {
  readonly area(): uint32;
}

implement Area for Rectangle {
  readonly area(): uint32 { return this.width * this.height; }
}

implement Rectangle {
  static square(side: uint32): Rectangle {
    return Rectangle { width: side, height: side };
  }
}

function twiceArea<T: Area>(shape: &readonly T): uint32 {
  return shape.area() * 2U;
}

function main(): int32 {
  let square: Rectangle = Rectangle::square(6U);
  if (twiceArea<Rectangle>(&square) == 72U) { return 0; }
  return 1;
}

