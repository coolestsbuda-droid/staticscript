// spec: §11.1
// The target-specific definitions collapse to one before name resolution.

#[cfg(os = "windows")]
const PATH_SEPARATOR: char = '\\';

#[cfg(not(os = "windows"))]
const PATH_SEPARATOR: char = '/';

#[cfg(all(os = "linux", arch = "x86_64"))]
function pageSize(): uintsize { return 4096US; }

#[cfg(not(all(os = "linux", arch = "x86_64")))]
function pageSize(): uintsize { return 0US; }

function main(): int32 {
  if (pageSize() > 0US || PATH_SEPARATOR != '\\') { return 0; }
  return 1;
}

