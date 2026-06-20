---
name: nolifer-sql
description: SQL-specific code review skill — parameterization, transactions, N+1 queries, SARGable WHERE clauses, indexing, migration safety, lock management. Loaded when .sql files or SQL queries detected in diff.
---

# NoLifer SQL Review Skill

## Objective

Review code diffs for SQL-specific quality issues: query safety, performance, transaction correctness, migration safety, and database design patterns. Also flags SQL-within-code (embedded SQL in Rust, Python, etc.).

## Scope

- **Review ONLY the diff** — analyze only new/changed `.sql` files AND SQL queries embedded in code files
- **Coverage**: `.sql` files, migration files, and SQL queries in any language (e.g., `sqlx::query()` in Rust, `cursor.execute()` in Python)
- **Excluded**: Universal quality (core-review), security (security skill — though SQL injection overlaps)

## Review Areas

### 1. Parameterization (Security Critical)

- **String concatenation**: ANY string concatenation in SQL is a potential injection vector.
- **`format!()` / f-strings / template literals**: In SQL construction — Critical security issue.
- **User input in queries**: Must be parameterized with bind variables (`$1`, `?`, `%s`).
- **Dynamic table/column names**: Can't be parameterized — use allowlists.

```rust
// CRITICAL — SQL injection
let query = format!("SELECT * FROM users WHERE id = {}", user_input);

// SAFE — parameterized
sqlx::query("SELECT * FROM users WHERE id = $1").bind(user_input)
```

### 2. Transactions

- **Missing transaction**: Multi-step operations (debit + credit) must be atomic.
- **Long-running transactions**: Holding transactions across HTTP calls, external API calls.
- **Transaction isolation level**: Default may not be sufficient — explicit `SERIALIZABLE` for critical paths.
- **Missing `COMMIT`/`ROLLBACK`**: Ensure proper transaction lifecycle.
- **Nested transactions**: Be aware of savepoint behavior.

```sql
-- CRITICAL — non-atomic multi-step operation
UPDATE accounts SET balance = balance - 100 WHERE id = 1;
UPDATE accounts SET balance = balance + 100 WHERE id = 2;
-- If first succeeds and second fails, money is lost!

-- SAFE — transactional
BEGIN;
UPDATE accounts SET balance = balance - 100 WHERE id = 1;
UPDATE accounts SET balance = balance + 100 WHERE id = 2;
COMMIT;
```

### 3. N+1 Queries

- **Loop with query inside**: Fetching in a loop — should be batched.
- **Missing JOIN**: Multiple queries that could be one JOIN.
- **Missing batch fetch**: `WHERE id IN (...)` instead of multiple `WHERE id = ?`.
- **ORM lazy loading**: Accessing relations triggers individual queries.

```python
# BAD — N+1 queries
for user in users:
    profile = db.query("SELECT * FROM profiles WHERE user_id = ?", user.id)
    # N queries for N users!

# GOOD — single query with JOIN
results = db.query("""
    SELECT u.*, p.* FROM users u
    LEFT JOIN profiles p ON p.user_id = u.id
    WHERE u.id IN (?, ?, ?)
""", user_ids)
```

### 4. SARGable WHERE Clauses

SARGable = Search Argument-able. The database can use an index.

- **Function on column**: `WHERE LOWER(name) = 'john'` — can't use index on `name`.
- **Wildcard prefix**: `WHERE name LIKE '%john'` — can't use index. `LIKE 'john%'` can.
- **Type mismatch**: `WHERE id = '123'` when `id` is integer — may prevent index usage.
- **`OR` with different columns**: `WHERE a = 1 OR b = 2` — may not use indexes. Consider UNION.
- **Implicit conversion**: `WHERE timestamp::text = '...'` — converts, losing index.

```sql
-- BAD — not SARGable, full table scan
WHERE LOWER(email) = 'user@example.com'
WHERE DATE(created_at) = '2024-01-01'
WHERE name LIKE '%john%'

-- GOOD — SARGable, can use index
WHERE email = 'user@example.com'              -- (use case-insensitive collation)
WHERE created_at >= '2024-01-01' AND created_at < '2024-01-02'
WHERE name LIKE 'john%'                        -- (prefix search)
```

### 5. Indexing

- **Missing index**: Foreign keys, frequently filtered columns, JOIN columns should be indexed.
- **Over-indexing**: Too many indexes slow down writes.
- **Composite index order**: Column order matters — `(tenant_id, created_at)` vs `(created_at, tenant_id)`.
- **Partial index**: `WHERE deleted_at IS NULL` for soft-delete queries.
- **Unique constraint**: Should be enforced at DB level, not just application level.

### 6. Migration Safety

- **Backward compatibility**: Migration should work with old code running (for zero-downtime deploy).
- **Locking DDL**: `ALTER TABLE` can lock the table — use `SET LOCAL lock_timeout` or pg_reorg.
- **Adding NOT NULL**: `ALTER TABLE ADD COLUMN x NOT NULL` — can fail on large tables. Add nullable, backfill, then set NOT NULL.
- **Dropping columns**: Should be multi-step: (1) stop using, (2) deploy, (3) drop column.
- **Data migration**: Large data migrations should be batched.
- **Rollback plan**: Every migration should have a down/rollback migration.

```sql
-- BAD — locks table, may fail on large tables
ALTER TABLE large_table ADD COLUMN new_col TEXT NOT NULL DEFAULT '';

-- GOOD — multi-step, safe
ALTER TABLE large_table ADD COLUMN new_col TEXT;         -- Step 1: nullable
UPDATE large_table SET new_col = '' WHERE new_col IS NULL; -- Step 2: backfill (batched)
ALTER TABLE large_table ALTER COLUMN new_col SET NOT NULL; -- Step 3: enforce
```

### 7. Lock Management

- **Row-level vs table-level**: `SELECT ... FOR UPDATE` for row-level lock.
- **Deadlock potential**: Acquire locks in consistent order across transactions.
- **`FOR UPDATE`**: Locks rows — ensure you actually need it.
- **`NOWAIT`**: Consider `SKIP LOCKED` for queue-like patterns.
- **Lock timeout**: Set `lock_timeout` for DDL operations.

### 8. Query Performance

- **`SELECT *`**: Fetches all columns — specify only needed columns.
- **Missing LIMIT**: Queries without `LIMIT` that could return large result sets.
- **Subquery vs JOIN**: `IN (subquery)` vs `JOIN` — sometimes equivalent, sometimes not.
- **`COUNT(*)`**: On large tables — consider approximate count or cached count.
- **`ORDER BY` without index**: Sorts in memory — ensure indexed column or limit result set.
- **Window functions**: `ROW_NUMBER()`, `RANK()` — can be expensive on large datasets.

### 9. Schema Design

- **Missing foreign key**: Relationship implied but not enforced at DB level.
- **`NULL` vs default**: Be explicit about nullable columns.
- **`ENUM` vs lookup table**: `ENUM` is rigid — lookup table is more flexible.
- **`TIMESTAMP` vs `TIMESTAMPTZ`**: Always prefer `TIMESTAMPTZ` for stored timestamps.
- **`UUID` vs `SERIAL`**: Consider performance implications of UUID primary keys (use UUIDv7 for ordered UUIDs).

### 10. Common Anti-Patterns

- **Entity-Attribute-Value (EAV)**: Flexible but slow — consider JSONB instead.
- **Polymorphic associations**: `related_type` + `related_id` — no FK constraint possible.
- **Multi-purpose columns**: `status` that means different things for different types.
- **God table**: One table with 100+ columns — should be split.

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter**: Analyze `.sql` files AND scan code files for embedded SQL queries.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled SQL patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Data loss, security vulnerability, production outage | SQL injection; non-atomic multi-step operation; locking DDL on large table; missing transaction on financial operation |
| **Major** | Significant performance issue, data integrity risk | N+1 query; `SELECT *` on large table; missing index on FK; `ALTER TABLE ADD NOT NULL` without backfill; missing rollback migration |
| **Minor** | Performance/readability papercut | Non-SARGable WHERE clause; missing LIMIT; `COUNT(*)` on large table; `ORDER BY` without index; `SELECT *` on small table |
| **Suggestion** | Improvement opportunity | Add partial index; use `SKIP LOCKED` for queue; use JSONB over EAV; add `TIMESTAMPTZ`; batch data migration |

## Output Format

```markdown
# NoLifer SQL Review Report — {sourceBranch}

## Highlights
- Quick-glance SQL quality issues that need immediate attention before merge.
- Include source label: `[sql]`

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
- SQL-specific quality review only
```
