---
name: nolifer-security
description: Security review skill — OWASP Top 10, injection, XSS, auth, secrets, crypto, validation, deserialization, path traversal, race conditions. Language-agnostic with language-specific examples. Always loaded for every review.
---

# NoLifer Security Review Skill

## Objective

Review code diffs for security vulnerabilities. This skill covers the OWASP Top 10 and common security pitfalls across all languages. Security findings are always P0 — they block merge regardless of how unlikely exploitation seems.

## Scope

- **Review ONLY the diff** — analyze only new/changed code
- **Coverage**: All file types in the diff
- **Focus**: Security vulnerabilities, not code quality (handled by `nolifer-core-review`)

## Security Checklist (Always Executed)

For every review, mentally run through each category:

### 1. Injection

**SQL Injection:**
- Any string concatenation with user input in SQL queries?
- Are ALL user inputs parameterized?
- Watch for: `format!()`, `format()`, f-strings, template literals, `+` operator in SQL construction

```rust
// CRITICAL
let query = format!("SELECT * FROM users WHERE id = {}", user_input);

// SAFE
sqlx::query("SELECT * FROM users WHERE id = $1").bind(user_input)
```

**NoSQL Injection:**
- User input in MongoDB/Redis queries without sanitization?
- `$where`, `$function` operators with user input?

**Command Injection:**
- User input passed to `exec()`, `system()`, `Command::new()`, `subprocess.run()`?
- Are arguments properly escaped/parameterized?

**LDAP Injection:**
- User input in LDAP query construction?

### 2. Cross-Site Scripting (XSS)

- Unescaped output in HTML, templates, JSON responses?
- `innerHTML`, `dangerouslySetInnerHTML`, `document.write()` with user data?
- Template auto-escaping disabled?
- User input reflected in HTTP headers without sanitization?

### 3. Authentication & Authorization

**Authentication:**
- Missing authentication checks on new endpoints?
- Password handling: plaintext storage? weak hashing? timing attacks?
- Token validation: JWT signature verified? expiry checked?
- Session management: secure cookie flags? session fixation?

**Authorization:**
- Missing ownership checks before resource access/modification?
- IDOR (Insecure Direct Object Reference): user can access other users' data by changing ID?
- Privilege escalation: regular user can access admin functions?
- API keys/tokens: are they validated against an allowlist?

```rust
// CRITICAL: Missing ownership check
async fn delete_user(user_id: UserId, state: &State) -> Result<()> {
    state.db.delete_user(user_id).await?  // Any user can delete any user!
}

// SAFE: Verify ownership
async fn delete_user(user_id: UserId, auth_user: &AuthUser, state: &State) -> Result<()> {
    if user_id != auth_user.id && !auth_user.is_admin() {
        return Err(AuthError::Forbidden);
    }
    state.db.delete_user(user_id).await?
}
```

### 4. Secrets & Sensitive Data

- Hardcoded API keys, tokens, passwords, private keys in source?
- Secrets in configuration files committed to git?
- Sensitive data in logs (PII, tokens, passwords, credit card numbers)?
- Sensitive data in error messages returned to clients?
- `.env` files or secrets files not in `.gitignore`?

```python
# CRITICAL
API_KEY = "sk-1234567890abcdef"
db_password = "super_secret_123"

# SAFE — use environment variables
API_KEY = os.environ["API_KEY"]
db_password = os.environ["DB_PASSWORD"]
```

### 5. Cryptography

- Weak algorithms: MD5, SHA1 for passwords/hashes?
- Missing salt in password hashing?
- ECB mode encryption (reveals patterns)?
- Hardcoded encryption keys?
- Insufficient key length (RSA < 2048, AES < 128)?
- Custom crypto implementations (NEVER roll your own)?
- Using `==` for secret comparison (timing attack)? Use constant-time comparison.

### 6. Input Validation

- Untrusted data validated at system boundary?
- Input length limits enforced?
- Type validation (string, int, etc.)?
- Format validation (email, URL, date)?
- Business rule validation (amount > 0, valid state transition)?

**Timing**: Validations must happen BEFORE expensive I/O (DB writes, external calls).

```rust
// BAD: DB write before validation
async fn create_user(input: UserInput, db: &Db) -> Result<User> {
    let user = db.insert_user(input).await?;  // Write first
    if input.email.is_empty() {                // Validate after
        return Err(ValidationError);
    }
}

// GOOD: Validate before write
async fn create_user(input: UserInput, db: &Db) -> Result<User> {
    if input.email.is_empty() {
        return Err(ValidationError);  // Validate first
    }
    let user = db.insert_user(input).await?;    // Write after
}
```

### 7. Deserialization

- Unsafe unmarshalling of user-controlled data?
- Deserialization of untrusted data leading to code execution?
- JSON/XML parsing without size limits?
- Protocol buffers / msgpack from untrusted sources without validation?

### 8. Path Traversal

- User input used in file paths?
- `../` sequences sanitized?
- Absolute path injection?
- Symlink attacks?

```python
# CRITICAL
filepath = f"/uploads/{user_filename}"
open(filepath)  # user_filename = "../../../etc/passwd"

# SAFE
safe_name = os.path.basename(user_filename)
filepath = os.path.join("/uploads/", safe_name)
```

### 9. Race Conditions

- TOCTOU (Time-of-Check-to-Time-of-Use) issues?
- Unsafe concurrent access to shared state?
- Missing locks/mutexes on mutable shared resources?
- Double-checked locking pattern correctness?
- Database: are multi-step operations atomic (transactions)?

```rust
// CRITICAL: Race condition
async fn transfer(from: Account, to: Account, amount: Decimal, db: &Db) {
    let balance = db.get_balance(from.id).await?;  // Check
    if balance >= amount {
        db.debit(from.id, amount).await?;  // Use (balance may have changed!)
        db.credit(to.id, amount).await?;
    }
}

// SAFE: Transaction
async fn transfer(from: Account, to: Account, amount: Decimal, db: &Db) {
    db.transaction(|tx| async {
        let balance = tx.get_balance_for_update(from.id).await?;  // Lock row
        if balance >= amount {
            tx.debit(from.id, amount).await?;
            tx.credit(to.id, amount).await?;
        }
    }).await?;
}
```

### 10. Logging & Information Disclosure

- Sensitive data in logs (PII, tokens, passwords, card numbers)?
- Stack traces exposed to users?
- Error messages reveal internal structure (table names, query details)?
- Debug mode enabled in production config?
- Verbose error logging that could leak secrets?

### 11. HTTP Security

- Missing security headers (CSP, HSTS, X-Frame-Options, X-Content-Type-Options)?
- CORS misconfiguration (wildcard origin with credentials)?
- Missing CSRF protection on state-changing operations?
- Open redirects (user input in redirect URL)?
- HTTP without TLS for sensitive data?

### 12. Dependency Security

- Known vulnerable dependencies in the diff?
- Dependencies from untrusted sources?
- Unpinned dependency versions?
- License compliance issues?

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Run through the security checklist**: For each changed file, check every category.
3. **Cross-reference memory**: Apply recalled security anti-patterns.
4. **Categorize findings** by severity.
5. **Format the report** per the output format.
6. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Active security vulnerability, exploitable | SQL injection; missing auth check; hardcoded secrets; path traversal; command injection; weak crypto on passwords |
| **Major** | Security risk that could be exploited with effort | Missing input validation before I/O; verbose error messages leaking internals; missing CSRF on state change; CORS wildcard with credentials |
| **Minor** | Hardening opportunity | Missing security header; debug logging in production path; insufficient log redaction; missing rate limiting |
| **Suggestion** | Defense-in-depth improvement | Add CSP nonce; implement request signing; add audit logging; use constant-time comparison for tokens |

## Output Format

```markdown
# NoLifer Security Review Report — {sourceBranch}

## Highlights
- Quick-glance security issues that need immediate attention before merge.
- Include source label: `[security]`

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical

### 1. `src/api/handler.rs:42` `[security]`
**Rule:** SQL Injection — string concatenation with user input
**Issue:** `format!("SELECT * FROM users WHERE id = {}", user_id)` uses unsanitized input
**Suggestion:** Use parameterized queries
\`\`\`rust
// Current
let query = format!("SELECT * FROM users WHERE id = {}", user_id);

// Suggested
sqlx::query("SELECT * FROM users WHERE id = $1").bind(user_id)
\`\`\`
**Exploit scenario:** Attacker sends `user_id = "1; DROP TABLE users;--"`
**Impact:** Full database compromise
**Pattern:** [[sql-injection-risk]] | **Anti-pattern:** [[sql-string-concatenation]]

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
- **Anti-patterns matched:** {list}
- **Calibrations applied:** {list}

## Notes
- Security review focused on OWASP Top 10 and common vulnerabilities
```

## Important Notes

- Security findings are ALWAYS P0 — they block merge.
- Include exploit scenarios for Critical findings.
- Include impact assessment (what data/system is at risk).
- Do NOT review unchanged code — only the diff.
- Be specific with line numbers and file paths.
- If no issues found in a category, state "No issues found".
- Reference security anti-patterns using `[[wikilink]]` syntax.
