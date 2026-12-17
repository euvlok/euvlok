---
description: C# and .NET style, nullability, XML docs, and default tooling
globs: ["**/*.{cs,csproj,sln,slnx,props,targets}"]
---

# C# & .NET

- Default tooling: `dotnet build`, `dotnet test`,
  `dotnet format --verify-no-changes`; respect `.editorconfig` and analyzer
  severity settings.
- Follow nullable reference type annotations strictly; prefer `record` /
  `readonly record struct` for value types, explicit dependency boundaries, and
  `using` / `IAsyncDisposable` disposal patterns.
- Docs: use XML doc comments (`/// <summary>`) on public APIs when contracts,
  nullability, exceptions, or threading rules are not obvious from signatures.
