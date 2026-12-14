// test: compile-pass
// spec: §7.2
// Exceptions are typed, declared in the signature, and marked with `try`.

struct ParseError { position: uintsize; }

function parseDecimal(text: string): uint32 throws ParseError {
  if (text.length == 0) { throw ParseError { position: 0 }; }
  var value: uint32 = 0;
  var index: uintsize = 0;
  while (index < text.length) {
    let digit: char = text[index];
    if (digit < '0' || digit > '9') { throw ParseError { position: index }; }
    value = value * 10 + ((digit as uint32) - 48);
    index += 1;
  }
  return value;
}

function sumTwo(first: string, second: string): uint32 throws ParseError {
  let a: uint32 = try parseDecimal(first);
  let b: uint32 = try parseDecimal(second);
  return a + b;
}

function readPort(text: string): uint32 {
  try {
    let port: uint32 = try parseDecimal(text);
    return port;
  } catch (error: ParseError) {
    return 0U;
  }
}

function main(): int32 { return 0; }
