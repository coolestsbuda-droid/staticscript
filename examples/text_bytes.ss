// spec: §2.3
// Strings are byte sequences; UTF-8 validation is an interface on core.

import { Utf8 } from "core";

function main(): int32 {
  let word: string = "hëllo";
  if (word.length != 6US) { return 1; }
  if (!word.isValidUtf8()) { return 2; }
  if (word.decodeAt(1US) != 0xEB) { return 3; }
  return 0;
}

