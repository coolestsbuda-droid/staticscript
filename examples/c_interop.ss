// spec: §8
// An opaque C handle is reachable only as a pointer.

opaque File;

extern "C" function fopen(path: *char, mode: *char): ?*File;
extern "C" function fclose(file: *File): int32;

function main(): int32 {
  unsafe {
    let file: ?*File = fopen("/dev/null".data, "r".data);
    if (file == null) { return 1; }
    if (fclose(file) != 0) { return 2; }
  }
  return 0;
}

