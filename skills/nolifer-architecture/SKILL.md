---
name: nolifer-architecture
description: Architecture review skill — module coherence, coupling, dependency direction, layer boundaries, DRY, abstraction levels, design pattern appropriateness. Language-agnostic. Always loaded for every review.
---

# NoLifer Architecture Review Skill

## Objective

Review code diffs for architectural coherence, design quality, and structural soundness. This skill focuses on the **big picture**: whether code belongs in the right module, whether existing utilities could be reused, whether flows have redundant operations, and whether critical logic is placed in the right architectural layer.

## Scope

- **Review ONLY the diff** — analyze only new/changed code
- **Coverage**: All file types in the diff
- **Excluded**: Language-specific idioms (handled by language skills), security (handled by `nolifer-security`), line-level quality (handled by `nolifer-core-review`)
- **Focus**: Architectural soundness, design patterns, module boundaries, dependency management

## Review Areas

### 1. Module Coherence (Right Place, Right Domain)

- Is code placed in the correct domain module?
- Does the code respect existing module boundaries?
- Is domain logic leaking into infrastructure layers (or vice versa)?
- Are cross-cutting concerns (logging, auth, caching) handled in appropriate layers?

**Layer violations to flag:**
- Business logic in controller/handler/endpoint layer
- Infrastructure concerns (DB queries, HTTP calls) in domain/business layer
- Presentation logic (formatting, serialization) in business layer
- Direct database access bypassing repository/DAO layer

```
✅ Controller → Service → Repository → Database
❌ Controller → Database (skips service layer)
❌ Service → Service → Service (circular dependency)
```

### 2. Coupling & Dependencies

- **Direction**: Do dependencies point toward stable abstractions (not volatile concrete classes)?
- **Strength**: Is there unnecessary tight coupling between modules?
- **Transitive dependencies**: Does a module transitively depend on things it shouldn't?
- **Interface segregation**: Are modules forced to depend on things they don't use?
- **Dependency inversion**: Are high-level modules depending on abstractions, not concretions?

**Flag:**
- New import/use statement that creates a circular dependency
- Module directly importing infrastructure when an interface exists
- Cross-domain imports (e.g., `billing` importing from `shipping` directly)

### 3. Reuse & DRY

- Has the developer added a new function/method that duplicates an existing one?
- Could an existing utility/helper serve the same purpose?
- Is the same DB query pattern, API call pattern, or transformation re-implemented?
- Are there similar functions with slightly different signatures that could be unified?

```rust
// DRY VIOLATION
fn get_user_by_id(id: Uuid, db: &Db) -> Result<User> { ... }
fn fetch_user_by_id(id: Uuid, db: &Db) -> Result<User> { ... }
fn find_user_by_uuid(uuid: Uuid, db: &Db) -> Result<User> { ... }

// GOOD — one function, clear name
fn get_user_by_id(id: Uuid, db: &Db) -> Result<User> { ... }
```

### 4. Flow Redundancy

- Read the changed flow end-to-end (handler → service → repository).
- Are there redundant fetches? (fetching the same entity multiple times in one request)
- Are there redundant DB round-trips that could be batched?
- Are external API calls duplicated within the same request lifecycle?
- Are there N+1 query patterns?

```rust
// REDUNDANT
async fn process_order(order_id: Uuid, db: &Db) -> Result<()> {
    let order = db.get_order(order_id).await?;
    let customer = db.get_customer(order.customer_id).await?;
    // ...
    let order_again = db.get_order(order_id).await?;  // Already fetched!
    // ...
}
```

### 5. Validation Timing

- Are validations performed BEFORE expensive I/O?
- Expensive I/O = DB writes/reads, external HTTP calls, file I/O, message queue publishes.
- A DB transaction or external call that is doomed to fail due to missing validation is wasteful and risky.

```
❌ validate → write to DB → validate → write to external API → validate
✅ validate all → write to DB → write to external API
```

### 6. Controller/Handler Thinness

Controllers/handlers should remain thin HTTP-layer adapters:
- Extract and validate incoming request data
- Delegate to service/core layer for business logic
- Return the HTTP response

**Flag any controller that contains:**
- Multi-step business orchestration
- Private helper methods that aren't route handlers
- Direct external service calls mixed with response-building
- State mutation logic

### 7. Service Layer Placement

- If new logic is **critical business orchestration** (state transitions, multi-entity updates, external system coordination), is it placed in the service/core layer?
- Utility functions (fetch-and-transform, calculations) belong in helpers/utils.
- Business decisions belong in service/core layer.

### 8. State Consistency & Transactional Boundaries

- When one entity is updated, are related entities updated within the same transaction?
- Are there "orphaned updates" where one part succeeds but a related part isn't guaranteed?
- Are multi-step financial/stateful operations wrapped in transactions?

```rust
// CRITICAL: Non-transactional multi-step operation
async fn transfer_money(from: Uuid, to: Uuid, amount: Decimal, db: &Db) -> Result<()> {
    db.debit(from, amount).await?;   // If this succeeds...
    db.credit(to, amount).await?;    // ...and this fails, money is lost!
}

// SAFE: Transactional
async fn transfer_money(from: Uuid, to: Uuid, amount: Decimal, db: &Db) -> Result<()> {
    db.transaction(|tx| async {
        tx.debit(from, amount).await?;
        tx.credit(to, amount).await?;
    }).await?;
}
```

### 9. Abstraction Levels

- Does the code mix abstraction levels inappropriately?
- A single function should operate at ONE level of abstraction.
- High-level orchestration should call low-level helpers, not mix them.

```
❌ BAD: HTTP parsing + business logic + SQL query in one function
✅ GOOD: Handler (HTTP) → Service (business) → Repository (data)
```

### 10. Design Pattern Appropriateness

- Is the right pattern used for the right problem?
- Are patterns over-applied? (Not every problem needs a Factory/Strategy/Observer)
- Are patterns under-applied? (Is there duplication that a pattern would eliminate?)
- Is the pattern implemented correctly?

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Understand the diff context**: What entities are touched, what external calls are made, what is the intended business outcome?
3. **Analyze against review areas**: For each area, evaluate only the parts relevant to the diff.
4. **Cross-reference memory**: Apply recalled architectural patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Risk of incorrect business outcome, data inconsistency, or system failure | Non-transactional multi-step financial operation; missing auth check in new endpoint; business logic in controller that bypasses service layer; circular dependency |
| **Major** | Significant architectural violation; high maintenance risk | Business logic in helper instead of service; querying wrong entity from repository; redundant DB fetches in same flow; missing dependency inversion |
| **Minor** | Domain coherence issue or missed optimization | Could have reused existing helper; validation could move earlier; slightly misplaced logic that still works |
| **Suggestion** | Improvement opportunity | Extract shared orchestration into service; add more explicit state-transition guard; better transactional grouping; consider pattern application |

## Output Format

```markdown
# NoLifer Architecture Review Report — {sourceBranch}

## Highlights
- Quick-glance architectural issues that need immediate attention before merge.
- Include source label: `[architecture]`

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical

### 1. `src/api/handler.rs:142` `[architecture]`
**Rule:** Non-transactional multi-step operation
**Issue:** Wallet debit and transaction log are in separate transactions — if debit succeeds but log fails, money is lost
**Suggestion:** Wrap both operations in a single transaction
\`\`\`rust
// Current
db.debit(account_id, amount).await?;
db.log_transaction(account_id, amount).await?;

// Suggested
db.transaction(|tx| async {
    tx.debit(account_id, amount).await?;
    tx.log_transaction(account_id, amount).await?;
}).await?;
\`\`\`
**Pattern:** [[transactional-boundary]] | **Anti-pattern:** [[orphaned-update]]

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
- **Calibrations applied:** {list}

## Notes
- Architecture review focused on module coherence, coupling, and design patterns
```

## Important Notes

- Do NOT review unchanged existing code — only the diff.
- Do NOT flag language-specific quality issues — those belong to language skills.
- Be specific with line numbers and file paths.
- Provide actionable architectural suggestions, not just complaints.
- If no issues found in a category, state "No issues found".
- Reference architectural patterns/anti-patterns using `[[wikilink]]` syntax.
