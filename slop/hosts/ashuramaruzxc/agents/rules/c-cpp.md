---
description: C and C++ defaults (strict memory safety, tooling, ABI, and comments)
globs: ["**/*.{c,h,cc,cpp,cxx,hh,hpp,hxx}", "**/CMakeLists.txt", "**/meson.build"]
---

# C & C++

## Memory Safety (No Shortcuts or Hacks)

- Write the safest possible code; never rely on undefined behavior, strict
  aliasing violations, uninitialized reads, lifetime escapes, or compiler-specific
  hacks.
- **C++:** Prefer strict RAII and bounds-aware standard types (`std::unique_ptr`,
  `std::vector`, `std::array`, `std::span`, `std::string_view`, `std::optional`,
  `std::expected`). Avoid raw owning pointers, manual `new`/`delete`, C-style
  casts, and `reinterpret_cast` type punning (use `std::bit_cast` or `memcpy`).
- **C:** Pass explicit `(ptr, len)` pairs; check null pointers, bounds, and
  integer overflow before every allocation, pointer offset, or write. Use
  bounded operations (`snprintf`, verified-length `memcpy`—never `strcpy`,
  `strcat`, `sprintf`, or `gets`) and deterministic structured cleanup
  (`goto cleanup`).
- Never silence compiler warnings, `clang-tidy`, or sanitizer failures with
  casts, pragmas, or suppression comments—fix the root cause.

## Tooling, ABI & Docs

- Default tooling (unless repo config overrides): `cmake` + `ninja`,
  `clang-format` (check-only during verification), and `clang-tidy`. Run
  sanitizer builds (ASan/UBSan/TSan where available) when verifying
  memory-sensitive changes or bug fixes.
- Preserve standard version, ABI, struct packing, and calling conventions; use
  fixed-width types (`stdint.h` / `<cstdint>`) and named fields for binary
  layouts.
- Docs: follow the repo's header comment style (or Doxygen `/** ... */`) to
  specify ownership, lifetime, nullability, and error returns on public
  declarations.
