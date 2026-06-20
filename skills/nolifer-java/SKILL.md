---
name: nolifer-java
description: Java/Kotlin-specific code review skill — null handling, resource management, exception hierarchy, immutability, concurrency, Optional usage. Loaded when .java/.kt files detected in diff.
---

# NoLifer Java Review Skill

## Objective

Review code diffs for Java/Kotlin-specific quality issues: null safety, resource management, exception design, immutability, concurrency correctness, and idiomatic patterns.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.java`, `.kt` files
- **Coverage**: All Java/Kotlin files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)

## Review Areas

### 1. Null Safety

- **Null without `Optional`**: Return `Optional<T>` instead of nullable `T` for query methods.
- **Null parameter checks**: Use `Objects.requireNonNull()` or `@NonNull` annotations for non-null parameters.
- **Nullable annotations**: `@Nullable` / `@Nonnull` should be used consistently.
- **Chained null checks**: `a.getB().getC()` — NullPointerException if any link is null. Use `Optional.map().flatMap()`.
- **`@Override` missing**: Missing on overridden methods — compiler won't catch signature changes.

```java
// BAD — NPE risk
public String getUserName(User user) {
    return user.getProfile().getName();  // NPE if profile is null!
}

// GOOD — Optional chain
public Optional<String> getUserName(User user) {
    return Optional.ofNullable(user)
        .map(User::getProfile)
        .map(Profile::getName);
}
```

### 2. Resource Management

- **Try-with-resources**: Always use for `AutoCloseable` resources (streams, connections, readers).
- **Missing `close()`**: Manual resource management without `finally` — resource leak on exception.
- **`finally` with null check**: Old pattern — try-with-resources is preferred.
- **Stream not closed**: `Stream<T>` is `AutoCloseable` — should be in try-with-resources.

```java
// BAD — resource leak on exception
InputStream is = new FileInputStream("data.txt");
String data = readAll(is);
is.close();  // Not called if readAll throws!

// GOOD
try (InputStream is = new FileInputStream("data.txt")) {
    String data = readAll(is);
}
```

### 3. Exception Design

- **Checked vs unchecked**: Don't use checked exceptions for programming errors — use `RuntimeException` subclasses.
- **Catching `Exception`**: Too broad — catch specific exceptions.
- **Catching `Throwable`**: Never — catches `OutOfMemoryError`, `StackOverflowError`.
- **Empty catch blocks**: `catch (Exception e) {}` — silently swallows errors.
- **Logging and re-throwing**: `catch + log + throw` — double-logs the same error. Either log OR re-throw.
- **Exception message quality**: Include context — what operation, what input, what was expected.

```java
// BAD — too broad, swallows
try {
    process(data);
} catch (Exception e) {
    // silently ignored
}

// GOOD — specific, wraps with context
try {
    process(data);
} catch (SQLException e) {
    throw new DataProcessingException("Failed to process user data for user " + userId, e);
}
```

### 4. Immutability

- **Mutable collections returned**: `return new ArrayList<>(items)` or unmodifiable wrapper instead of internal mutable list.
- **Setter methods**: Consider builder pattern or immutable objects instead of mutable beans.
- **`final` missing**: Fields that shouldn't change should be `final`.
- **`String` vs `StringBuilder`**: `String` concatenation in loops should use `StringBuilder`.
- **`var` (Java 10+)**: Acceptable for local variables, but don't reduce readability.

```java
// BAD — internal state exposed
public List<User> getUsers() {
    return users;  // Caller can modify internal list!
}

// GOOD — defensive copy or unmodifiable
public List<User> getUsers() {
    return List.copyOf(users);  // or Collections.unmodifiableList(users)
}
```

### 5. Concurrency

- **`synchronized` on `this`**: Too coarse — use dedicated lock objects.
- **`synchronized` on String**: Interned strings share locks — unintended contention.
- **`volatile` misuse**: `volatile` doesn't make compound operations atomic (e.g., `count++`).
- **`HashMap` in concurrent context**: Should be `ConcurrentHashMap`.
- **`SimpleDateFormat` shared**: Not thread-safe — use `DateTimeFormatter`.
- **Double-checked locking**: Must use `volatile` for the checked field.
- **`AtomicInteger` etc.**: For lock-free atomic operations.

```java
// CRITICAL — race condition
private int count = 0;
public void increment() {
    count++;  // Not atomic! Read-modify-write race condition
}

// GOOD
private final AtomicInteger count = new AtomicInteger(0);
public void increment() {
    count.incrementAndGet();
}
```

### 6. Optional Usage

- **`Optional.get()` without `isPresent()`**: Can throw `NoSuchElementException`.
- **`Optional` as field**: `Optional` is not serializable — don't use as field type.
- **`Optional` as parameter**: Not recommended — use method overloading or nullable.
- **`Optional.of(null)`**: Throws NPE — use `Optional.ofNullable()` for nullable values.
- **`Optional.orElse()` vs `Optional.orElseGet()`**: `orElse()` always evaluates, even when value is present — use `orElseGet()` for expensive defaults.

```java
// BAD
String name = optional.get();  // NoSuchElementException if empty!
String config = optional.orElse(loadDefaultConfig());  // Always loads, even if present!

// GOOD
String name = optional.orElse("Unknown");
String config = optional.orElseGet(() -> loadDefaultConfig());  // Only loads if needed
```

### 7. Stream API

- **Manual loops over streams**: `for` loops that could be `.stream().filter().map().collect()`.
- **Side effects in streams**: `peek()` with side effects, `forEach` modifying state.
- **Collectors**: Use appropriate collectors (`toList()`, `toMap()`, `groupingBy()`).
- **Parallel streams**: `.parallelStream()` — flag unless clearly beneficial (can cause contention).
- **`Stream` not consumed**: Stream created but not collected/terminated.

### 8. Annotations

- **`@Override`**: Should always be present on overridden methods.
- **`@FunctionalInterface`**: On functional interfaces (single abstract method) for clarity.
- **`@SuppressWarnings`**: Flag unless accompanied by comment explaining why.
- **Lombok overuse**: `@Data`, `@Builder` on everything — consider readability.

### 9. Kotlin-Specific (if .kt files)

- **`!!` (non-null assertion)**: Can throw NPE — use safe call `?.` with `?:` default.
- **`lateinit var`**: Without `::isInitialized` check — can throw `UninitializedPropertyAccessException`.
- **`var` over `val`**: Should default to `val` (immutable), use `var` only when needed.
- **Platform types**: Java interop without nullability annotations — treat as nullable.
- **Coroutines**: Missing `suspend`, blocking calls in coroutine, wrong dispatcher.

```kotlin
// BAD
val name: String = user.name!!  // NPE if null!

// GOOD
val name: String = user.name ?: "Unknown"
```

### 10. Code Hygiene

- **`System.out.println`**: Debug prints left in code — use proper logging.
- **Unused imports**: Should be removed.
- **Raw types**: `List` instead of `List<String>` — loses type safety.
- **`@Deprecated` usage**: Using deprecated APIs without justification.
- **Magic numbers**: Unexplained constants — extract as named constants.

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter to Java/Kotlin files**: Only analyze `.java`, `.kt` files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled Java/Kotlin patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | NPE risk, resource leak, data race, deadlock | NPE from unchecked null; resource not closed; `HashMap` in concurrent context; `synchronized` on wrong object; `!!` in Kotlin |
| **Major** | Significant quality/maintainability issue | Empty catch block; `Optional.get()` without check; mutable collection returned; `var` over `val`; raw types; missing `@Override` |
| **Minor** | Quality/readability papercut | `System.out.println` left in; `@SuppressWarnings` without comment; missing `final` on field; unnecessary `orElse` evaluation |
| **Suggestion** | Improvement opportunity | Use Stream API over manual loop; use `ConcurrentHashMap`; use builder pattern; add nullability annotations |

## Output Format

```markdown
# NoLifer Java Review Report — {sourceBranch}

## Highlights
- Quick-glance Java/Kotlin quality issues that need immediate attention before merge.
- Include source label: `[java]`

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical
[...]

## 🟠 Major
[...]

## 🟡 Minor
[...]

## 💡 Suggestions
[...]

## 🤖 AI Extended Review
### 🔴 Critical
[...]
### 🟠 Major
[...]
### 🟡 Minor
[...]
### 💡 Suggestions
[...]

---

## Memory Context Applied
- **Patterns matched:** {list}
- **Anti-patterns matched:** {list}

## Notes
- Java/Kotlin-specific quality review only
```
