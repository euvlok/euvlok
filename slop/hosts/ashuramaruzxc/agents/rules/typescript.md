---
description: TypeScript and JavaScript typing, TSDoc/JSDoc, and tooling
globs: ["**/*.{ts,tsx,js,jsx,mjs,cjs}"]
---

# TypeScript & JavaScript

- Use the project's configured formatter, linter, and type checker (Biome,
  ESLint, Prettier, `tsc`); never run competing formatters.
- Distinguish compile-time types from runtime validation—validate untrusted
  external data at boundaries instead of casting.
- Docs: use TSDoc/JSDoc only where behavior is not obvious from types; omit
  redundant `@param` / `@returns` type annotations in TypeScript.
