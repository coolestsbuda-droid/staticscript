// spec: §13.2
// This entry module imports a declaration from geometry/lib.ss.

import { Rectangle } from "./geometry/lib";

function main(): int32 {
  let shape: Rectangle = Rectangle { width: 8U, height: 5U };
  if (shape.area() == 40U) { return 0; }
  return 1;
}

