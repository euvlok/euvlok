---
description: Java style, nullability, Javadoc, and default tooling
globs: ["**/*.java", "**/pom.xml", "**/build.gradle", "**/build.gradle.kts"]
---

# Java

- Default tooling: use the project wrapper first (`./gradlew`, `./mvnw`),
  falling back to `gradle` or `mvn`. Preserve the repo's configured Java
  version and checkstyle/spotless/errorprone settings.
- Prefer generics, `record` types for immutable values, explicit imports, and
  try-with-resources; match the project's nullability / `Optional` conventions.
- Docs: use Javadoc (`/** ... */`) on public APIs for non-obvious contracts,
  nullability, and thrown exceptions; avoid boilerplate restating signatures.
