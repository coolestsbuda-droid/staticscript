// test: compile-pass
// spec: §4
// Static dispatch is the default; `dynamic` requests a vtable call explicitly.

interface Shape { readonly area(): float32; }

class Circle implements Shape {
  private radius: float32;
  constructor(radius: float32) { this.radius = radius; }
  readonly area(): float32 { return 3.14159F * this.radius * this.radius; }
}

class Rectangle implements Shape {
  private width: float32;
  private height: float32;
  constructor(width: float32, height: float32) { this.width = width; this.height = height; }
  readonly area(): float32 { return this.width * this.height; }
}

function areaOf<T: Shape>(shape: &readonly T): float32 { return shape.area(); }
function areaOf(shape: &readonly dynamic Shape): float32 { return shape.area(); }

function main(): int32 {
  let circle: Circle = Circle(2.0F);
  let rectangle: Rectangle = Rectangle(2.0F, 3.0F);
  let staticArea: float32 = areaOf<Circle>(&readonly circle);
  let dynamicArea: float32 = areaOf(&readonly dynamic circle);
  let otherArea: float32 = areaOf<Rectangle>(&readonly rectangle);
  return 0;
}
