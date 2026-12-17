---
name: binary-re
description: >-
  Reverse engineering, decompilation, and binary debugging for native binaries
  (Ghidra MCP, GDB, LLDB, objdump, otool, nm, strings, hexyl), .NET/CLR
  assemblies (ilspycmd, netcoredbg), and Java/JVM bytecode (cfr, javap, jdb).
  Activate when analyzing binaries, decompiling or annotating code, inspecting
  Mach-O/ELF/PE/CLR/JVM layouts, or debugging native or managed runtime state.
---

# Binary Reverse Engineering & Debugging

## Evidence & Address Discipline

- Distinguish static inference from runtime-verified behavior. Never present an
  unverified decompiler guess as observed fact.
- Always state whether addresses are file offsets, Ghidra image-base VAs, or
  runtime ASLR-rebased addresses; verify image base (`get_metadata` /
  `set_image_base`) before correlating static and dynamic addresses.
- Verify critical decompiler output against disassembly or bytecode—decompiled
  pseudocode can hide calling-convention mismatches, inline assembly, tail
  calls, async state machines, bridge methods, or stack aliasing.
- Keep binary, hex, disassembly, and decompiler dumps bounded; never dump entire
  binaries, assemblies, or JARs into context.

## Native Binaries (`ghidra` MCP, `lldb`, `gdb`)

- **Ghidra MCP:** Check `list_instances` and `connect_instance` (or
  `list_open_programs`) first. Use `list_tool_groups` / `load_tool_group` to
  load only the groups needed.
- Recover structure in order: strings/xrefs (`search_strings`, `get_xrefs_to` /
  `get_xrefs_from`) -> call graph -> prototypes and types
  (`set_function_prototype`, `set_variable_type`) -> batched renames
  (`batch_rename_function_components`). Verify key functions with
  `disassemble_function`, call `save_program` after meaningful passes, and never
  silently overwrite existing user-authored symbols, comments, or types.
- **GDB / LLDB:** Never launch an interactive REPL in a non-interactive shell.
  Always use batch mode (or `omp`'s `debug` DAP tool / `eval` binary helpers):
  - `lldb --batch -o 'b <sym>' -o 'run' -o 'bt' -o 'register read' -- <bin>`
  - `gdb -batch -nx -ex 'set pagination off' -ex '<cmd>' --args <bin>`
- **Host vs. target:** On macOS, prefer `lldb` and `otool` for local Mach-O
  binaries; reserve `gdb` and `objdump` for ELF, Linux, or remote `gdbserver`
  targets. Use `nm`, `strings`, and `hexyl` for quick static inspection.

## CLR / .NET Assemblies (`ilspycmd`, `netcoredbg`)

- Narrow the target before decompiling:
  - List entities/resources: `ilspycmd -l c,i,s,d,e <asm.dll>` or
    `--list-resources`
  - Decompile one type or member: `ilspycmd -t <Namespace.Type> <asm.dll>` or
    `-m <doc-id-or-metadata-token> <asm.dll>` (pass `-r <dir>` for dependency
    resolution; `-p -o <dir>` only when a full project export is needed).
- Check raw IL (`ilspycmd -il`) and metadata/PDB dumps (`--dump-table <Table>
  --json`, `--dump-pdb --json`) when verifying compiler-generated closures,
  async state machines, `unsafe` pointer math, or obfuscated control flow.
- **Debugging:** Prefer DAP (`omp`'s `debug` tool) with `netcoredbg`, or drive
  `netcoredbg --interpreter=mi` non-interactively; never leave an interactive
  debugger prompt hanging.

## JVM / Java Bytecode (`cfr`, `javap`, `jdb`)

- Inspect archive entries first (`jar tf <app.jar>`), then target specific
  classes or methods with `cfr`: pass `--jarfilter <regex>`,
  `--methodname <name>`, `--extraclasspath <cp>`, or `--outputdir <dir>` (add
  `--antiobf true` for obfuscated bytecode).
- Verify subtle control flow, generics erasure, synthetic/bridge methods,
  annotations, and exact descriptors against `javap -c -p -v <Class>`.
- **Debugging (`jdb`):** Launch the target with JDWP
  (`-agentlib:jdwp=transport=dt_socket,server=y,suspend=y,address=127.0.0.1:<port>`)
  and drive `jdb -attach 127.0.0.1:<port>` non-interactively via stdin script or
  heredoc (or DAP when available); never block on an interactive `jdb` prompt.
