# Anti-Patterns — Known Bad Practices

> This file is part of NoLifer's **canonical memory** (Layer 1).
> Anti-patterns are bad practices that should be flagged in reviews. Each has
> a wikilink `[[name]]` that can be referenced in findings.
>
> To contribute: edit this file and submit a PR. `git pull` to get updates.

---

## Universal Anti-Patterns

### [[orphaned-update]]
**Severity:** Critical
**Description:** One part of a multi-step operation succeeds but a related part isn't guaranteed.
**Why it's bad:** Leaves the system in an inconsistent state.
**Fix:** Wrap in a transaction.
**Example:**
```rust
// BAD
db.debit(from, amount).await?;
db.credit(to, amount).await?;  // If this fails, money is lost

// GOOD
db.transaction(|tx| async {
    tx.debit(from, amount).await?;
    tx.credit(to, amount).await?;
}).await?;
```
**Related:** [[transactional-boundary]]

### [[swallowed-error]]
**Severity:** Major
**Description:** Catching an error and silently ignoring it (`.ok()`, `catch + pass`, `unwrap_or_default()`).
**Why it's bad:** Hides bugs, makes debugging impossible.
**Fix:** Log and re-throw, or handle explicitly.
**Example:**
```rust
// BAD
let val = result.ok().unwrap_or_default();

// GOOD
let val = result.context("operation failed")?;
```

### [[god-function]]
**Severity:** Major
**Description:** A single function that does validation, transformation, persistence, and notification.
**Why it's bad:** Hard to test, hard to maintain, violates SRP.
**Fix:** Split into focused helper functions.
**Example:**
```rust
// BAD — does everything
fn handle_request(req: Request) -> Response {
    validate_input(&req)?;
    transform_data(&mut req.data);
    db.save(&req)?;
    send_notification(&req.user)?;
    build_response(&req)
}

// GOOD — orchestrates focused helpers
fn handle_request(req: Request) -> Response {
    let validated = validate(req)?;
    let transformed = transform(validated);
    let saved = db.save(transformed)?;
    notify(saved.user)?;
    build_response(saved)
}
```

### [[magic-number]]
**Severity:** Minor
**Description:** Unexplained numeric constants in code.
**Why it's bad:** Reader doesn't know what the number represents.
**Fix:** Extract as named constant.
**Example:**
```rust
// BAD
if retries > 3 { ... }

// GOOD
const MAX_RETRIES: u32 = 3;
if retries > MAX_RETRIES { ... }
```

### [[stale-todo]]
**Severity:** Minor
**Description:** TODO/FIXME without a ticket number or timeline.
**Why it's bad:** Never gets done, accumulates as tech debt.
**Fix:** Link to ticket, or do it now.

---

## Rust Anti-Patterns

### [[rust-unwrap-in-production]]
**Severity:** Critical
**Description:** Using `unwrap()` or `expect()` on `Option`/`Result` in non-test code.
**Why it's bad:** Panics at runtime on `None`/`Err`.
**Fix:** Use `?`, `ok_or_else`, `unwrap_or`, `unwrap_or_default`.
**Example:**
```rust
// BAD
let user = fetch_user(id).unwrap();

// GOOD
let user = fetch_user(id).ok_or_else(|| AppError::NotFound(id))?;
```
**Related:** [[rust-result-propagation]]

### [[rust-clone-on-copy]]
**Severity:** Major
**Description:** Calling `.clone()` on a `Copy` type (integers, floats, bools).
**Why it's bad:** Unnecessary — `Copy` types are copied automatically.
**Fix:** Remove `.clone()`.

### [[rust-lock-across-await]]
**Severity:** Critical
**Description:** Holding a `Mutex`/`RwLock` guard across an `.await` point.
**Why it's bad:** Can deadlock — other tasks waiting for the lock are blocked.
**Fix:** Drop the lock before `.await`.
**Example:**
```rust
// BAD
let mut state = mutex.lock().await;
let data = fetch().await;  // Lock held!
state.update(data);

// GOOD
let data = {
    let mut state = mutex.lock().await;
    state.prepare()
}; // Lock dropped
let data = fetch().await;
```

### [[rust-string-where-str]]
**Severity:** Major
**Description:** Using `String` in function signatures where `&str` would suffice.
**Why it's bad:** Unnecessary allocation, prevents borrowing.
**Fix:** Use `&str` for read-only string parameters.
**Example:**
```rust
// BAD
fn greet(name: String) { println!("{}", name); }

// GOOD
fn greet(name: &str) { println!("{}", name); }
```

---

## Haskell Anti-Patterns

### [[haskell-partial-function]]
**Severity:** Critical
**Description:** Using `head`, `tail`, `init`, `last`, `fromJust`, `read`, `!!` in production code.
**Why it's bad:** Crashes on edge cases (empty list, Nothing, parse failure).
**Fix:** Use `listToMaybe`, `readMaybe`, pattern matching.
**Example:**
```haskell
-- BAD
let first = head list

-- GOOD
case list of
    (x:_) -> process x
    []    -> throwError EmptyListError
```

### [[haskell-unsafe-perform-io]]
**Severity:** Critical
**Description:** Using `unsafePerformIO` in pure code without extreme justification.
**Why it's bad:** Breaks referential transparency, side effects hidden in pure code.
**Fix:** Make the function `IO`, or use a proper effect system.

### [[haskell-lazy-io]]
**Severity:** Major
**Description:** Using `readFile`, `hGetContents` in production — lazy I/O.
**Why it's bad:** Resource leaks, unpredictable execution order.
**Fix:** Use streaming libraries (`conduit`, `pipes`, `streaming`).

---

## TypeScript Anti-Patterns

### [[ts-any-type]]
**Severity:** Major
**Description:** Using `any` type.
**Why it's bad:** Bypasses type system, no safety guarantees.
**Fix:** Use proper types, or `unknown` with type narrowing.

### [[ts-floating-promise]]
**Severity:** Critical
**Description:** Promise not awaited or `.catch()`-ed.
**Why it's bad:** Silent failures, unhandled rejections crash the process.
**Fix:** Always `await` or `.catch()`.

### [[ts-non-null-assertion]]
**Severity:** Major
**Description:** Using `!` (non-null assertion operator).
**Why it's bad:** Can cause runtime TypeError if value is actually null/undefined.
**Fix:** Use optional chaining `?.` and nullish coalescing `??`.

---

## Python Anti-Patterns

### [[py-mutable-default-arg]]
**Severity:** Critical
**Description:** Mutable default argument (`def f(items=[])`).
**Why it's bad:** The default is created once and shared across all calls.
**Fix:** Use `None` as default, create mutable inside function.
**Example:**
```python
# BAD
def add(item, items=[]):
    items.append(item)

# GOOD
def add(item, items=None):
    if items is None:
        items = []
    items.append(item)
```

### [[py-bare-except]]
**Severity:** Critical
**Description:** `except:` without specifying exception type.
**Why it's bad:** Catches `KeyboardInterrupt`, `SystemExit`, hides all errors.
**Fix:** Catch specific exceptions: `except ValueError:`, `except (TypeError, ValueError):`.

### [[py-blocking-in-async]]
**Severity:** Critical
**Description:** Blocking calls (`time.sleep()`, `requests.get()`, sync file I/O) in async functions.
**Why it's bad:** Blocks the entire event loop.
**Fix:** Use async alternatives (`asyncio.sleep()`, `aiohttp`, `aiofiles`).

---

## Go Anti-Patterns

### [[go-unchecked-error]]
**Severity:** Major
**Description:** Ignoring a returned error (`_ = fn()` or `result, _ := fn()`).
**Why it's bad:** Errors are returned for a reason — ignoring hides failures.
**Fix:** Always check errors, even if just to log.

### [[go-goroutine-leak]]
**Severity:** Critical
**Description:** `go func()` without a way to stop or wait for the goroutine.
**Why it's bad:** Goroutine runs forever, leaks memory, may hold resources.
**Fix:** Use `context.Context` for cancellation, `sync.WaitGroup` for waiting.

### [[go-defer-in-loop]]
**Severity:** Major
**Description:** `defer` inside a loop.
**Why it's bad:** Deferred functions don't run until the enclosing function returns — resources accumulate.
**Fix:** Extract loop body to a separate function, or close manually.

---

## SQL Anti-Patterns

### [[sql-injection-risk]]
**Severity:** Critical
**Description:** String concatenation in SQL query construction.
**Why it's bad:** Allows SQL injection — full database compromise.
**Fix:** Use parameterized queries with bind variables.
**Example:**
```rust
// BAD
let query = format!("SELECT * FROM users WHERE id = {}", user_input);

// GOOD
sqlx::query("SELECT * FROM users WHERE id = $1").bind(user_input)
```
**Related:** [[sql-parameterized-queries]]

### [[sql-n-plus-one]]
**Severity:** Major
**Description:** N+1 query pattern — fetching in a loop instead of batching.
**Why it's bad:** N queries instead of 1 — kills performance.
**Fix:** Use `WHERE id IN (...)` or JOIN.

### [[sql-non-sargable]]
**Severity:** Minor
**Description:** WHERE clause that can't use an index.
**Why it's bad:** Full table scan — slow on large tables.
**Fix:** Rewrite to avoid functions on indexed columns.

### [[sql-select-star]]
**Severity:** Minor
**Description:** `SELECT *` instead of listing columns.
**Why it's bad:** Fetches unnecessary data, breaks if schema changes.
**Fix:** List only needed columns: `SELECT id, name, email FROM users`.
