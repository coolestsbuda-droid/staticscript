// spec: §1.6
// The first StaticScript program writes a message through C.

extern "C" function write(fileDescriptor: int32, buffer: *char, count: uintsize): intsize;

const STANDARD_OUTPUT: int32 = 1;

function main(): int32 {
  let message: string = "Hello, StaticScript\n";
  unsafe {
    let written: intsize = write(STANDARD_OUTPUT, message.data, message.length);
  }
  return 0;
}

