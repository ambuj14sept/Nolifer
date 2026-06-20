# Patterns — Known Good Practices

> This file is part of NoLifer's **canonical memory** (Layer 1).
> Patterns are good practices that code should follow. Each pattern has a
> wikilink `[[name]]` that can be referenced in review findings.
>
> To contribute: edit this file and submit a PR. `git pull` to get updates.

---

## Universal Patterns

### [[early-return-guard-clause]]
**Description:** Use early returns to handle edge cases before the main logic.
**When to use:** When a function has preconditions that must be met.
**Example:**
```rust
fn process(data: Option<Data>) -> Result<()> {
    let data = data.ok_or_else(|| Error::MissingData)?;
    // ... main logic
}
```
**Related:** [[rust-result-propagation]], [[error-explicit-over-implicit]]

### [[error-explicit-over-implicit]]
**Description:** Prefer returning errors over throwing/catching exceptions.
**When to use:** For expected failures (not bugs).
**Example:**
```rust
fn find_user(id: Uuid) -> Result<User, UserError> { ... }
```
**Related:** [[early-return-guard-clause]], [[rust-result-propagation]]

### [[fail-fast-validation]]
**Description:** Validate inputs at system boundaries, not deep in call stacks.
**When to use:** At API entry points, request handlers, service boundaries.
**Example:**
```rust
fn handler(req: Request) -> Response {
    if req.user_id.is_empty() {
        return error(400, "user_id required");
    }
    // ... proceed with validated input
}
```
**Related:** [[validation-before-io]]

### [[validation-before-io]]
**Description:** Perform all validation before expensive I/O operations.
**When to use:** Before DB writes, external API calls, file I/O.
**Example:**
```rust
// Validate first
validate_input(&input)?;
// Then do I/O
db.insert(input).await?;
```
**Related:** [[fail-fast-validation]]

### [[transactional-boundary]]
**Description:** Multi-step state mutations must be wrapped in a transaction.
**When to use:** When multiple DB writes must succeed or fail together.
**Example:**
```rust
db.transaction(|tx| async {
    tx.debit(from, amount).await?;
    tx.credit(to, amount).await?;
    tx.log_transaction(from, to, amount).await?;
}).await?;
```
**Related:** [[orphaned-update]], [[atomic-state-transition]]

### [[atomic-state-transition]]
**Description:** State transitions should be atomic — no intermediate observable states.
**When to use:** When changing entity status (e.g., Pending → Active).
**Related:** [[transactional-boundary]]

### [[controller-thin-adapter]]
**Description:** Controllers/handlers should only extract, validate, delegate, return.
**When to use:** Always — controllers are HTTP adapters, not business logic containers.
**Related:** [[service-layer-orchestration]]

### [[service-layer-orchestration]]
**Description:** Business orchestration belongs in service/core layer, not controllers.
**When to use:** Multi-step business logic, state transitions, external coordination.
**Related:** [[controller-thin-adapter]]

---

## Rust Patterns

### [[rust-result-propagation]]
**Description:** Use `?` operator to propagate errors cleanly.
**When to use:** When you can't handle the error locally.
**Example:**
```rust
let user = db.get_user(id)?;  // Propagates error to caller
```
**Related:** [[error-explicit-over-implicit]], [[early-return-guard-clause]]

### [[rust-iterator-chaining]]
**Description:** Use iterator adaptors (`map`, `filter`, `collect`) instead of manual loops.
**When to use:** When transforming collections.
**Example:**
```rust
let names: Vec<_> = users.iter()
    .filter(|u| u.is_active())
    .map(|u| u.name())
    .collect();
```

### [[rust-borrow-not-clone]]
**Description:** Borrow with `&T` instead of cloning when the original outlives the use.
**When to use:** When you don't need ownership.
**Example:**
```rust
// BAD
fn print_name(user: User) { println!("{}", user.name); }
// GOOD
fn print_name(user: &User) { println!("{}", user.name); }
```

### [[rust-option-combinators]]
**Description:** Use `map`, `and_then`, `ok_or_else` instead of manual `match`.
**When to use:** When transforming `Option`/`Result`.
**Example:**
```rust
let name = user.map(|u| u.name).unwrap_or_default();
```

---

## Haskell Patterns

### [[haskell-bracket-pattern]]
**Description:** Use `bracket`/`withXXX` for resource-safe acquire-release.
**When to use:** For file handles, connections, locks.
**Example:**
```haskell
withFile "data.txt" ReadMode $ \h -> do
    contents <- hGetContents h
    process contents
```

### [[haskell-explicit-errors]]
**Description:** Return `Either`/`Maybe` for expected failures, not exceptions.
**When to use:** For domain errors (notFound, validation, conflict).
**Example:**
```haskell
findUser :: UserId -> IO (Either UserError User)
```

### [[haskell-text-over-string]]
**Description:** Use `Text` for all production string handling, not `String`.
**When to use:** Always in production code.
**Rationale:** `String = [Char]` — O(n) indexing, high memory overhead.

### [[haskell-strict-fold]]
**Description:** Use `foldl'` (strict) instead of `foldr` (lazy) for accumulators.
**When to use:** When accumulating a value (sum, product, count).
**Example:**
```haskell
sumList = foldl' (+) 0  -- Strict, no space leak
```

---

## TypeScript Patterns

### [[ts-optional-chaining]]
**Description:** Use `?.` for safe property access on nullable objects.
**Example:**
```typescript
const name = user?.profile?.name ?? "Unknown";
```

### [[ts-discriminated-union]]
**Description:** Use discriminated unions for state machines and variants.
**Example:**
```typescript
type RequestState =
  | { status: 'idle' }
  | { status: 'loading' }
  | { status: 'success'; data: Response }
  | { status: 'error'; error: Error };
```

---

## Python Patterns

### [[py-context-manager]]
**Description:** Use `with` for resource management.
**Example:**
```python
with open("data.txt") as f:
    data = f.read()
```

### [[py-none-default]]
**Description:** Use `None` as default for mutable arguments, not the mutable itself.
**Example:**
```python
def add_item(item, items: list | None = None):
    if items is None:
        items = []
    items.append(item)
```

---

## Go Patterns

### [[go-error-wrapping]]
**Description:** Wrap errors with context using `%w`.
**Example:**
```go
return fmt.Errorf("fetch user %d: %w", id, err)
```

### [[go-context-propagation]]
**Description:** Pass `context.Context` to all I/O functions.
**Example:**
```go
func FetchUser(ctx context.Context, id string) (*User, error)
```

---

## SQL Patterns

### [[sql-parameterized-queries]]
**Description:** Always use bind variables for user input in SQL.
**Example:**
```rust
sqlx::query("SELECT * FROM users WHERE id = $1").bind(user_id)
```
**Related:** [[sql-injection-risk]]

### [[sql-sargable-where]]
**Description:** Write WHERE clauses that can use indexes.
**Example:**
```sql
-- SARGable
WHERE created_at >= '2024-01-01' AND created_at < '2024-01-02'
-- Non-SARGable
WHERE DATE(created_at) = '2024-01-01'
```

### [[sql-batch-over-loop]]
**Description:** Use batch queries instead of N+1 loop queries.
**Example:**
```sql
-- Instead of N queries
SELECT * FROM profiles WHERE user_id IN (?, ?, ?)
```
