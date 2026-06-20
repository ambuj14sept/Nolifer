---
name: nolifer-rust
description: Rust-specific code review skill — unwrap/expect, ownership/borrowing, iterators, async safety, Send/Sync, error types, unsafe, lifetimes, derive ordering. Loaded when .rs files detected in diff.
---

# NoLifer Rust Review Skill

## Objective

Review code diffs for Rust-specific quality issues: idiomatic practices, ownership/borrowing correctness, async safety, error handling patterns, and type system usage. Focus only on Rust-specific concerns — universal quality is handled by `nolifer-core-review`.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.rs` files
- **Coverage**: All `.rs` files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)
- **Excluded**: Business logic correctness (unless it causes a Rust-specific issue)

## Review Areas

### 1. Option & Result Handling

- `unwrap()` / `expect()` in non-test code (always flag)
- Manual `match` on `Option`/`Result` where `map`, `and_then`, `or_else`, `unwrap_or`, `unwrap_or_default`, or `?` would be cleaner
- `ok_or` vs `ok_or_else` (use `ok_or_else` for non-trivial error construction)
- `if let Some(x) = ... { ... } else { return None }` → use `?` or `map`

```rust
// BAD
let val = option.unwrap();  // Panics on None!
let result = match option {
    Some(x) => x,
    None => return None,
};

// GOOD
let val = option.ok_or_else(|| AppError::NotFound)?;
let val = option.map(|x| x * 2)?;
```

### 2. Ownership & Borrowing

- `String` where `&str` (or `Cow<'_, str>`) suffices in function signatures
- Unnecessary `.clone()` (especially on `Copy` types or when borrowing works)
- Redundant `&` / `*` deref patterns
- `Rc` / `Arc` / `RefCell` usage without clear justification comment
- Taking ownership when a reference would work

```rust
// BAD
fn process(data: String) {  // Takes ownership unnecessarily
    println!("{}", data);
}

// GOOD
fn process(data: &str) {  // Borrows
    println!("{}", data);
}
```

### 3. Iterators & Collections

- Manual `for` loops that could be `.filter().map().collect()`
- `.iter()` vs `.into_iter()` vs `.iter_mut()` appropriateness
- Unnecessary `.collect()` before further iteration
- `Vec::push` in a loop where `extend` or `collect` works
- Missing iterator adaptors (chain, zip, enumerate, etc.)

```rust
// BAD
let mut result = Vec::new();
for item in items {
    if item.is_valid() {
        result.push(item.value());
    }
}

// GOOD
let result: Vec<_> = items.iter()
    .filter(|i| i.is_valid())
    .map(|i| i.value())
    .collect();
```

### 4. Error Handling

- Verbose `match` or `if let` when `?` propagates cleanly
- Custom error types should derive `thiserror::Error` or use `std::error::Error`, not ad-hoc strings
- `Result<T, Box<dyn std::error::Error>>` in library code (should use concrete error types)
- Silently swallowing errors with `.ok()` or `unwrap_or_default()` without logging
- Error messages without context (no operation name, no relevant IDs)

```rust
// BAD
let val = result.ok().unwrap_or_default();  // Silent failure!
let err = Box::new(format!("something went wrong"));  // String errors

// GOOD
let val = result.context("failed to fetch user")?;  // Propagate with context
#[derive(Debug, thiserror::Error)]
enum AppError {
    #[error("user not found: {0}")]
    NotFound(Uuid),
}
```

### 5. Async Safety

- `.await` inside `for` loops (sequentializes work; suggest `join_all`, `FuturesUnordered`, or `tokio::spawn`)
- `spawn` vs `join` inappropriateness (spawning when sequential is fine, or vice versa)
- **Holding locks across `.await` points** (Critical — can deadlock)
- Missing `Send`/`Sync` bound in async boundary (task spawning, channels)
- `std::sync::Mutex` in async code (should use `tokio::sync::Mutex` if held across `.await`)

```rust
// CRITICAL: Holding lock across .await — potential deadlock!
let mut state = mutex.lock().await;
let result = fetch_data().await;  // Lock held during await!
state.update(result);

// SAFE: Drop lock before await
{
    let mut state = mutex.lock().await;
    state.prepare();
} // Lock dropped here
let result = fetch_data().await;
```

### 6. Control Flow

- `match` with a single arm should be `if let` or `while let`
- Long `if/else if/else` chains should be `match` on an enum or `matches!` macro
- Deeply nested conditionals should use early returns
- Unnecessary `else` after `return`/`?`/`break`/`continue`

```rust
// BAD
if status == Status::Active {
    ...
} else if status == Status::Inactive {
    ...
} else {
    ...
}

// GOOD
match status {
    Status::Active => ...,
    Status::Inactive => ...,
    Status::Pending => ...,
}
```

### 7. Unsafe Code

- `unsafe` blocks without `// SAFETY:` justification comments
- `unsafe` in public API without clear documentation of invariants
- `unsafe` when safe alternatives exist (`UnsafeCell` vs `Cell`, raw pointers vs references)
- Missing bounds checks before pointer dereference

### 8. Patterns & Idioms

- Field-by-field access instead of destructuring
- Manual `Default` implementation instead of `#[derive(Default)]` when trivial
- Missing `Into` / `From` for cheap conversions between related types
- Manual `Option` unwrapping instead of `as_ref()` / `as_deref()`
- `matches!(x, Pattern)` macro vs verbose `match` returning bool

### 9. Types & Traits

- `Box<dyn Trait>` where generics + `impl Trait` would work (avoids allocation)
- Manual `Drop` implementations that could use RAII patterns
- `#[derive(...)]` attribute ordering inconsistency (alphabetical is conventional)
- Missing `Clone`, `Copy`, `Debug`, `PartialEq` on simple data structs
- `pub` visibility wider than needed

### 10. Code Hygiene

- Unused imports, unused variables, unnecessary `mut`
- Leftover `dbg!`, `println!`, `todo!`, `unimplemented!` in committed code
- Dead code / large commented-out blocks
- Naming convention violations:
  - `snake_case` for functions/variables
  - `PascalCase` for types/enums
  - `SCREAMING_SNAKE_CASE` for constants/statics
- Public items missing doc comments (`///`)

### 11. Lifetimes

- Unnecessary explicit lifetime annotations when elision works
- Lifetime annotations that are too restrictive
- Missing lifetime annotations when needed (returning references)
- Self-referential structs (usually an anti-pattern)

### 12. Concurrency

- `Rc` in multi-threaded context (should be `Arc`)
- `RefCell` in multi-threaded context (should be `Mutex`/`RwLock`)
- Missing `Arc` when sharing across threads
- Data races: concurrent reads + writes without synchronization
- Channel usage: unbounded channels, missing backpressure

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter to Rust files**: Only analyze `.rs` files. Skip `target/`, generated files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled Rust patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime panic risk, memory unsafety, async deadlock | `unwrap()`/`expect()` in production; `unsafe` without justification; holding lock across `.await`; missing `Send`/`Sync` bound in async; `Rc` across threads |
| **Major** | Significant readability/maintainability issue, idiomatic violation | camelCase in API; redundant `.clone()` on `Copy` types; `if/else` chain → `match`; `.await` in loop without concurrency; function > 80 lines; missing `?` with verbose `match`; `String` where `&str` suffices |
| **Minor** | Quality/readability papercut | Stale doc comment; missed `if let` opportunity; `println!`/`dbg!` left in; minor naming inconsistency; unnecessary `mut` |
| **Suggestion** | Improvement opportunity | Extract helper for duplicated pattern; use `matches!` macro; DRY between functions; missing `Default` derive; reorder derives alphabetically |

## Output Format

```markdown
# NoLifer Rust Review Report — {sourceBranch}

## Highlights
- Quick-glance Rust quality issues that need immediate attention before merge.
- Include source label: `[rust]`

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical

### 1. `src/file.rs:42` `[rust]`
**Rule:** Avoid `unwrap()` in production code
**Issue:** `unwrap()` on `Option` returned by `fetch_user()` — panics if user doesn't exist
**Suggestion:** Use `ok_or_else` with proper error type
\`\`\`rust
// Current
let user = fetch_user(&id).unwrap();

// Suggested
let user = fetch_user(&id).ok_or_else(|| AppError::NotFound(format!("user {}", id)))?;
\`\`\`
**Pattern:** [[rust-unwrap-in-production]]

---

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
- Rust-specific quality review only
- Business logic and universal quality reviewed by other skills
```

## Important Notes

- Do NOT review unchanged existing code — only the diff.
- Do NOT flag business logic or security — those are handled by other skills.
- Be specific with line numbers and file paths.
- Provide actionable before/after snippets.
- If no issues found in a category, state "No issues found".
- Prefer conciseness: flag pattern once per file with "(also occurs on lines X, Y)".
- Reference Rust patterns using `[[wikilink]]` syntax.
