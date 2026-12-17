---
description: Python style, typing, docstrings, and default tooling
globs: ["**/*.py", "**/pyproject.toml"]
---

# Python

- Default tooling (unless repo config overrides): `uv`, `ruff check`,
  `ruff format`, and `ty check`; default to 80 columns when unconfigured.
- Typing: use built-in generics (`list[T]`, `dict[K, V]`), `X | None`,
  `collections.abc` parameter types, and (`frozen=True`) dataclasses for values.
- Docstrings: follow the repo's docstring style (otherwise PEP 257 / Google
  style); omit parameter and return types already expressed in type annotations.
