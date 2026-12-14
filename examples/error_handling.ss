// spec: §7.2
// Expected failures use typed throws values instead of unwinding.

struct ParseError {
  position: uintsize;
}

function parseDecimal(text: string): uint32 throws ParseError {
  if (text.length == 0US) { throw ParseError { position: 0US }; }
  var value: uint32 = 0U;
  var index: uintsize = 0US;
  while (index < text.length) {
    let digit: char = text[index];
    if (digit < '0' || digit > '9') {
      throw ParseError { position: index };
    }
    value = value * 10U + ((digit as uint32) - 48U);
    index += 1US;
  }
  return value;
}

function readPort(text: string): uint32 {
  try {
    let port: uint32 = try parseDecimal(text);
    return port;
  } catch (error: ParseError) {
    return 0U;
  }
}

function main(): int32 {
  if (readPort("8080") == 8080U) { return 0; }
  return 1;
}

