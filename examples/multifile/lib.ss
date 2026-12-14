// spec: §13.2
// Supporting module for the multifile crate example.

export struct Rectangle {
  width: uint32;
  height: uint32;
}

export interface HasArea {
  readonly area(): uint32;
}

implement HasArea for Rectangle {
  readonly area(): uint32 { return this.width * this.height; }
}
