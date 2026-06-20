---
name: nolifer-go
description: Go-specific code review skill — error checking, goroutine leaks, defer ordering, interface pollution, nil checks, context propagation. Loaded when .go files detected in diff.
---

# NoLifer Go Review Skill

## Objective

Review code diffs for Go-specific quality issues: error handling patterns, goroutine safety, defer correctness, interface design, nil safety, and idiomatic Go patterns.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.go` files
- **Coverage**: All Go files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)

## Review Areas

### 1. Error Handling

- **Unchecked errors**: Go functions return errors — every `_ = fn()` or ignored `err` is a potential bug.
- **`err == nil` checks**: Prefer `if err != nil` pattern (positive check).
- **Error wrapping**: Use `fmt.Errorf("doing X: %w", err)` to preserve error chain. Don't use `%v` or `%s` — loses `errors.Is`/`errors.As` capability.
- **Custom error types**: Use `errors.New()` for static messages, `fmt.Errorf()` for formatted, sentinel errors for comparison.
- **Sentinel errors**: `if err == ErrNotFound` — prefer `errors.Is(err, ErrNotFound)` for wrapped errors.

```go
// BAD — unchecked error
result, _ := DoSomething()  // Error silently ignored

// BAD — loses error chain
return fmt.Errorf("failed: %v", err)

// GOOD
result, err := DoSomething()
if err != nil {
    return fmt.Errorf("do something: %w", err)
}
```

### 2. Goroutine Safety

- **Goroutine leaks**: `go func()` without a way to stop or wait — goroutine runs forever.
- **Data races**: Concurrent reads/writes to shared variables without synchronization.
- **Missing `sync.WaitGroup`**: Spawned goroutines not waited on — main exits before they finish.
- **`sync.Mutex` vs `sync.RWMutex`**: Use `RWMutex` when reads dominate.
- **Channel misuse**: Unbuffered channels, deadlocks, goroutine starvation.

```go
// CRITICAL — goroutine leak + data race
func processData(items []Item) {
    for _, item := range items {
        go func() {
            process(item)  // Captures loop variable! + never stopped
        }()
    }
    // Function returns — goroutines still running with no way to wait
}

// GOOD
func processData(items []Item) {
    var wg sync.WaitGroup
    for _, item := range items {
        item := item  // Capture loop variable
        wg.Add(1)
        go func() {
            defer wg.Done()
            process(item)
        }()
    }
    wg.Wait()
}
```

### 3. Defer Correctness

- **Defer in loops**: Deferred functions don't execute until function returns — resource leak in loops.
- **Defer ordering**: LIFO — last deferred runs first. Ensure cleanup order is correct.
- **Defer in hot paths**: Defer has overhead — avoid in tight loops.
- **Missing defer for cleanup**: Resources opened without `defer Close()`.

```go
// BAD — defer in loop, files never closed until function returns
for _, path := range paths {
    f, _ := os.Open(path)
    defer f.Close()  // All files stay open until function returns!
    process(f)
}

// GOOD
for _, path := range paths {
    func() {
        f, err := os.Open(path)
        if err != nil {
            return
        }
        defer f.Close()  // Closed when inner func returns
        process(f)
    }()
}
```

### 4. Interface Design

- **Interface pollution**: Don't define interfaces before multiple implementations exist ("premature abstraction").
- **Large interfaces**: Interfaces should be small (1-3 methods). The bigger the interface, the smaller the value.
- **Accept interfaces, return structs**: Functions should accept interface types but return concrete types.
- **`any` (alias for `interface{}`): Flag unless truly needed — loses type safety.
- **Empty interface**: `interface{}` should be `any` in Go 1.18+.

```go
// BAD — interface before multiple implementations
type UserStore interface {
    Get(id string) (*User, error)
    Create(u *User) error
    Update(u *User) error
    Delete(id string) error
    List() ([]*User, error)
    // ... 10 more methods
}

// GOOD — small interface, accept interface return struct
type UserGetter interface {
    Get(id string) (*User, error)
}
func NewService(getter UserGetter) *Service { ... }
```

### 5. Nil Safety

- **Nil pointer dereference**: Accessing fields on potentially nil pointer without check.
- **Nil interface**: An interface is nil only if both type and value are nil. `var i *MyType; var iface interface{} = i; iface != nil` — surprising!
- **Nil map/slice**: Reading from nil map/slice is safe (returns zero value), but writing to nil map panics.
- **Nil channel**: Sending to or receiving from nil channel blocks forever — can be intentional in select.

```go
// CRITICAL — nil pointer dereference
func process(user *User) {
    name := user.Name  // Panics if user is nil!
}

// GOOD
func process(user *User) {
    if user == nil {
        return
    }
    name := user.Name
}

// CRITICAL — nil map write
var m map[string]int
m["key"] = 1  // Panics! Must make() first

// GOOD
m := make(map[string]int)
m["key"] = 1
```

### 6. Context Propagation

- **Missing `context.Context`**: Functions doing I/O should accept `ctx context.Context` as first parameter.
- **`context.Background()` in handlers**: Should use the request's context, not background.
- **`context.TODO()`**: Acceptable for prototyping, flag in production code.
- **Context cancellation**: Long-running operations should check `ctx.Err()` or use `select`.
- **Context values**: Don't use context for passing optional parameters — use explicit parameters.

```go
// BAD — no context, can't cancel/time out
func FetchUser(id string) (*User, error) {
    return db.Query("SELECT * FROM users WHERE id = $1", id)
}

// GOOD — context-aware
func FetchUser(ctx context.Context, id string) (*User, error) {
    return db.QueryContext(ctx, "SELECT * FROM users WHERE id = $1", id)
}
```

### 7. Idiomatic Go Patterns

- **`for range`**: Use `for _, v := range slice` — don't manually index.
- **`if init; cond`**: Use `if err := doSomething(); err != nil` — keep error check close to call.
- **Early return**: Use guard clauses, avoid deep nesting.
- **Named return values**: Use for documentation, not for naked returns (unless function is very short).
- **`iota`**: For enums, but be careful with implicit values.
- **Struct embedding**: Embed for composition, not for "inheritance".

### 8. Code Hygiene

- **Unused imports/variables**: Go compiler enforces this, but flag in non-compiling diffs.
- **`fmt.Println`/`fmt.Printf`**: Debug prints left in production code.
- **`panic`/`os.Exit`**: In library code — should return errors instead.
- **Global state**: Package-level `var` that's mutable — concurrency hazard.
- **`init()` functions**: Side effects at import time — flag and suggest explicit initialization.

### 9. Concurrency Patterns

- **Fan-out/fan-in**: For parallel processing with result collection.
- **Pipeline**: For streaming processing.
- **`errgroup.Group`**: For goroutines with error propagation and cancellation.
- **Worker pool**: For bounded concurrency.
- **`sync.Once`**: For initialization that must happen exactly once.

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter to Go files**: Only analyze `.go` files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled Go patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime crash, data race, goroutine leak, deadlock | Nil pointer dereference; goroutine with no exit path; data race without mutex; writing to nil map; `panic` in production |
| **Major** | Significant quality/maintainability issue | Unchecked error; error not wrapped with `%w`; missing context.Context; defer in loop; large interface; global mutable state |
| **Minor** | Quality/readability papercut | `fmt.Println` left in; `context.TODO()` in production; missing early return; unnecessary `any`; `init()` with side effects |
| **Suggestion** | Improvement opportunity | Use `errgroup` for parallel goroutines; extract small interface; use `sync.Once` for init; use named return for documentation |

## Output Format

```markdown
# NoLifer Go Review Report — {sourceBranch}

## Highlights
- Quick-glance Go quality issues that need immediate attention before merge.
- Include source label: `[go]`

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
- Go-specific quality review only
```
