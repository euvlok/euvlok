# Tenjin Style (Comments, Docstrings, and File Naming)

Keep comments and docstrings sparse and concrete. If deleting a comment loses
zero information, leave it out.

## 1. Writing Style

- **Stay sparse.** Code that reads cleanly on its own (parsers, small helpers,
  direct mappings) needs zero inline comments. Explain intent, tradeoffs,
  quirks, or what breaks without the code; never narrate what it does.
- **Keep comments current.** Remove stale comments and never leave remarks about
  the prompt or editing process.
- **Skip context already in the symbol or file.** Do not open docstrings with
  `"This function..."`, `"Helper that..."`, or `"Provides a way to..."`. Jump
  straight to the behavior or caveat.
- **Use plain verbs.** Prefer `needs`, `breaks`, `skips`, `runs`, `keeps`,
  `falls back to`, `doesn't` over padded phrasing (`ensure`, `facilitate`,
  `leverage`, `utilize`, `robust`, `comprehensive`, `seamless`, `streamline`,
  `delve`, `crucial`, `straightforward`, `note that`, `in order to`,
  `it is worth noting`, `serves as`, `helps prevent`).
- **Keep phrasing natural:**
  - Skip em-dashes in prose; use parentheses, commas, colons, or two short
    sentences.
  - Skip contrastive filler (`"not X, but Y"`, `"rather than X, Y"`) and
    three-adjective padding (`"fast, reliable, and scalable"`).
  - Vary length naturally. Short fragments belong in inline notes; plain
    sentences belong in docstrings. Contractions (`don't`, `won't`, `can't`)
    are fine.
  - Keep docblocks tight: one summary line unless there is a real invariant,
    side effect, or failure mode to call out.
  - In READMEs and docs, prefer bare facts, tables, and runnable command blocks
    over multi-paragraph narrative explanations.
- **Match the room:**
  - Personal dotfiles and host configs: short fragments and casual phrasing are
    fine (`# email`, `# disk benchmark`, `# maybe except hyprland because of
    new cursor protocol`).
  - Public repos, libraries, and docstrings: direct, plain, and serious.

## 2. Comment and Section Conventions

Match the surrounding file first; otherwise use these patterns:

- **Bracketed section blocks** (grouped Nix lists, imports, keys, mounts,
  casks, extensions):
  - Primary: `### --- Section --- ###` at both top and bottom of the group.
  - Wide hardware/storage/boot fences:
    `### ---------------/dev/hddpool-------------------- ###` (paired).
  - Flat section opener (no closing line needed): `# --- Section ---`.
  - Nested sub-lists: `## -- Section -- ##` (paired).
  - CSS / JSONC / C-style blocks: `/* ----- SECTION ----- */`.
- **Compact category labels** inside dense attrsets or package lists: 1-3 words
  (`# Networking`, `# Utils`, `# HTTP`, `# lvm2`, `# yubico`).
- **Inline notes:** crisp fragments right after the item:
  - `./msmtp.nix # email`
  - `fio # disk benchmark`
  - `"character_name": "example",  # usually will be directory name`
- **Blockers and action tags:**
  - `#! <caveat or upstream blocker>` (e.g. `#! wait until the next lts kernel`)
  - `#todo: <specific fix>` (concrete task, never vague)
- **Commented-out code:** keep only when there is an explicit reason to bring
  it back later, with a one-line note on why it is off. Delete dead leftovers.

### Reference Examples

```nix
### --- networking --- ###
./forgejo/forgejo.nix
./mail/mail.nix
./nginx.nix
### --- networking --- ###

### --- utilities --- ###
./msmtp.nix # email
./vaultwarden.nix
### --- utilities --- ###
```

```nix
# Torrent and Media
"\"media.tenjin.com. 10800 IN CNAME www.tenjin.com.\"" # Jellyfin instance
# Utils
"\"uptime.tenjin.com. 10800 IN CNAME www.tenjin.com.\"" # uptime check (should be outsourced)
# "igc" # No longer needed in initrd might get handy in a future, Intel 2.5gbe NIC
#! wait until the next lts kernel
```

```python
"character_name": "example",  # usually will be directory name
# Make compatible with every possible DE
# maybe except hyprland because of new cursor protocol
```

## 3. Standardized Docstrings (Google and Microsoft)

Match the repository's existing doc-comment style first; otherwise use the
language standard below. Default to **no docstring** on private, internal, or
self-evident functions, methods, and classes. On public APIs, default to a
single summary line; document non-obvious contracts, invariants, side effects,
and failure modes only when a caller cannot infer them from the name and types.
Never repeat types already in the signature.

### Google Style

- **Python (Google Python Style Guide):**
  - Triple double-quotes `"""One-line summary."""` on one line if nothing else
    is needed.
  - Add a blank line and short body only for real behavior, side effects, or
    edge cases.
  - Include `Args:`, `Returns:`, `Yields:`, `Raises:`, or `Attributes:` only
    for fields that need explanation beyond their type hints.
- **C / C++ (Google C++ Style Guide):**
  - `//` comments right above declarations in headers (use `///` only if the
    repo runs Doxygen).
  - State ownership, nullability, lifetime, and thread-safety rules in plain
    prose; skip `@param` boilerplate.
- **Go / Shell:**
  - Go: `// SymbolName ...` directly above exported declarations, plain and
    short.
  - Shell: brief `#` header only on standalone scripts (arguments, env vars
    read, exit behavior).

### Microsoft Style

- **C# / .NET (Microsoft XML docs):**
  - `/// <summary>...</summary>` on public types and members.
  - Add `<param name="...">`, `<returns>`, `<exception cref="...">`, and
    `<remarks>` only when they add real contract info or failure modes.
- **TypeScript / JavaScript (Microsoft TSDoc):**
  - `/** One-line summary. */` for simple exports; multi-line `/** ... */` with
    `@param`, `@returns`, `@throws`, `@remarks` only for non-obvious behavior
    or constraints the TS types cannot express.
- **PowerShell:**
  - Comment-based help (`.SYNOPSIS`, `.PARAMETER`, `.EXAMPLE`) only on public
    scripts or exported module functions.

### Other Core Languages

- **Rust:** `///` (items) and `//!` (module/crate docs). Add `# Errors` and
  `# Panics` when relevant; `# Safety` is mandatory on every `unsafe fn`.
- **Java / Kotlin:** Javadoc / KDoc `/** ... */` with `@param`, `@return`,
  `@throws` only where contracts are not self-evident.
- **Nix:** RFC 145 `/** ... */` only on reusable library functions; never put
  docblocks on plain NixOS or home module attrsets.

## 4. Standardized File Naming

Follow an existing repo's naming convention first. For new files or greenfield
projects, use the language ecosystem standard:

| Language / Domain | Source Files | Entrypoints / Modules | Tests |
| --- | --- | --- | --- |
| **Nix** | `kebab-case.nix` | `default.nix` or `<dir>.nix` | `<name>.nix` |
| **Python** | `snake_case.py` | `__init__.py`, `__main__.py` | `test_<name>.py` |
| **Rust** | `snake_case.rs` | `lib.rs`, `main.rs`, `<mod>.rs` | `tests/<name>.rs` |
| **C** | `snake_case.c`, `.h` | `main.c` | `<name>_test.c` |
| **C++** | `snake_case.cc`/`.cpp`, `.h`/`.hpp` | `main.cc`/`.cpp` | `<name>_test.cc` |
| **C# / .NET** | `PascalCase.cs` (matches type) | `Program.cs`, `I<Name>.cs` | `<Type>Tests.cs` |
| **Java** | `PascalCase.java` (matches type) | `Main.java` | `<Type>Test.java` |
| **Kotlin** | `PascalCase.kt` or descriptive | `Main.kt` | `<Type>Test.kt` |
| **TypeScript / JS** | `kebab-case.ts` (`PascalCase.tsx` UI) | `index.ts` | `<name>.test.ts` |
| **Go** | `snake_case.go` | `main.go`, `<pkg>.go` | `<name>_test.go` |
| **Shell** | `kebab-case.sh` (or `snake_case.sh`) | no ext if CLI | `<name>.bats`/`.sh` |
| **Config / Docs** | `kebab-case.{toml,yaml,json,md}` | `README.md`, `AGENTS.md` | n/a |

Rules for all languages:

- Never use spaces or mixed casing in filenames (`My_file-2.py`).
- Keep names short and concrete; drop redundant prefixes already encoded by the
  parent directory (`services/nginx.nix`, not `services/nginx-service.nix`).
- Use lowercase ASCII for cross-platform safety on case-insensitive macOS
  filesystems (except where the language requires `PascalCase` or root docs).
