// test: run-pass
// spec: §2.1, §2.3
// expect-exit: 0
// A string is bytes: `.length` counts bytes and UTF-8 checks live in `core`.

import { Utf8 } from "core";

function main(): int32 {
  let word: string = "hëllo";                 // h, ë (C3 AB), l, l, o
  if (word.length != 6US) { return 1; }

  let lead: char = word[1US];
  if (lead != '\xC3') { return 2; }

  let cut: string = word.slice(1US, 2US);     // half of a UTF-8 sequence is allowed
  if (cut.length != 1US) { return 3; }

  let valid: bool = word.isValidUtf8();
  if (valid == false) { return 4; }

  let raw: string = "Hello \xCE\xFF";
  if (raw.isValidUtf8()) { return 5; }

  let point: ?uint32 = word.decodeAt(1US);
  if ((point ?? 0) != 0xEB) { return 6; }

  let middle: ?uint32 = word.decodeAt(2US);   // inside the sequence C3 AB
  if (middle != null) { return 7; }

  return 0;
}
