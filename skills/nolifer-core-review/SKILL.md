---
name: nolifer-core-review
description: Universal code review skill — language-agnostic checks for code quality, correctness, maintainability, and testing standards. Always loaded for every review. Applies to all file types.
---

# NoLifer Core Review Skill

## Objective

Review code diffs for universal quality issues: correctness, maintainability, error handling, testing standards, and code design heuristics that apply across ALL languages. This is the foundational review skill — always loaded regardless of detected languages.

## Scope

- **Review ONLY the diff** — analyze only new/changed code, not existing unchanged code
- **Coverage**: All file types in the diff
- **Excluded**: Language-specific idioms (handled by language skills), security vulnerabilities (handled by `nolifer-security`), architecture/design (handled by `nolifer-architecture`)
- **Focus**: Universal quality dimensions that transcend specific languages

## Review Areas

### 1. Function Design — Cohesion Over Line Count

The real question: does this function do ONE thing?

**Signs a function is well-sized (regardless of lines):**
- You can describe its purpose in one sentence without "and"
- It operates at a single level of abstraction
- Each line contributes to the same goal
- It calls well-named helpers rather than inlining logic

**Signs a function needs splitting (even if under 50 lines):**
- You need section comments (`// validate`, `// transform`, `// persist`)
- It mixes abstraction levels (HTTP call + JSON parsing + business logic)
- Boolean flag parameters that change behavior significantly
- Multiple return statements with different semantics

**Orchestration functions are fine** — a 60-line function that purely composes focused helpers is good design.

### 2. Correctness

- **Logic errors**: Does the code do what the problem statement says it should?
- **Edge cases**: Empty collections, null/None/undefined, boundary values, off-by-one
- **Race conditions**: TOCTOU issues, unsafe concurrent access, missing synchronization
- **State machine violations**: Invalid state transitions, missing state checks
- **Error propagation**: Are errors caught and handled? Or silently swallowed?
- **Resource leaks**: Are resources (files, connections, locks) properly released?

### 3. Error Handling

- **Explicit over implicit**: Prefer returning errors over throwing/catching
- **Fail fast**: Validate at boundaries, not deep in call stacks
- **Provide context**: Include operation name, relevant IDs, and cause in error messages
- **Don't swallow**: Catching exceptions and logging without re-throwing hides bugs
- **Separate concerns**: Business errors vs system errors vs transient errors
- **User safety**: Never expose internal details (stack traces, SQL) to clients
- **Graceful degradation**: Can the system continue operating if this operation fails?

### 4. Naming Standards

- **Reveal intent**: `calculateOrderTotal` not `calc`
- **Be specific**: `activeUserEmails` not `users`
- **Use domain language**: Match terms from product/business requirements
- **Consistency**: Follow existing conventions in the file/project
- **Avoid abbreviation soup**: `ptPartitionQ` okay locally, terrible in public API
- **Booleans**: `isProcessed`, `hasPermission`, `canRetry`, `shouldNotify`
- **Effects**: Verbs for mutating (`save`, `delete`), nouns for querying (`totalPrice`)

### 5. Module Design

- **Single Responsibility**: Can you describe the module without "and"?
- **Stable Dependencies**: Does it depend on things less likely to change?
- **Information Hiding**: Are implementation details concealed behind a clean interface?
- **Discoverability**: Can a new developer guess where a function lives?
- **Cohesion**: Do all functions in the module work toward the same purpose?

### 6. Testing Standards

- **Behavior over implementation**: Refactoring shouldn't break tests
- **Arrange-Act-Assert**: Structure tests clearly
- **Given-When-Then**: For complex scenarios
- **Cover the matrix**:
  - Happy path
  - Invalid input
  - Boundary values
  - Empty/null collections
  - Concurrent access
  - Failure of dependencies
- **Mock realism**: Do mocks behave like real dependencies?
- **Flakiness**: Tests should be deterministic
- **Test coverage**: Are new code paths tested?

### 7. Code Hygiene

- **Dead code**: Commented-out blocks, unused imports, unused variables
- **Debug leftovers**: `print`, `console.log`, `dbg!`, `println!`, `System.out.println` in committed code
- **TODOs/FIXMEs**: Ticket numbers attached? Timeline? Or just rotting?
- **Magic numbers**: Unexplained constants — extract as named constants
- **Copy-paste**: Duplicated logic across files (DRY)
- **Comment quality**: Comments explain WHY, not WHAT. Stale comments are worse than no comments.

### 8. Change-Type Specific Checks

**New Features:**
1. Does it meet requirements completely?
2. Are edge cases handled?
3. Is there test coverage?
4. Is documentation updated?

**Bug Fixes:**
1. Does it fix the root cause, not symptoms?
2. Is there a regression test?
3. Does it introduce side effects?
4. Are there similar bugs elsewhere? (Pattern check)

**Refactors:**
1. Behavioral parity: does output remain identical?
2. Performance impact: faster, slower, neutral?
3. Complexity: reduced or increased?
4. Rollback safety: can this be reverted cleanly?

**Dependency Updates:**
1. Changelog reviewed for breaking changes?
2. Security patches included?
3. Compatibility with existing code?
4. License compliance?

### 9. Cross-Cutting Concerns

**Observability:**
- Are operations logged at appropriate levels?
- Can errors be traced to root cause?
- Are structured logs used (not just strings)?
- Metrics: latency percentiles, throughput, error rates?

**Operational Readiness:**
- Graceful degradation under load?
- Circuit breakers on external calls?
- Rate limiting / throttling?
- Resource bounds (timeouts, connection pools, memory)?

**Maintainability:**
- Can a new dev understand this in 6 months?
- Is there a README or code comment explaining WHY?
- Are magic numbers/constants documented?

## Parameters

- `diff_text` (optional): When invoked as a subagent, the diff text is provided directly in the prompt.
- `diff_path` (optional): Path to a file containing the pre-fetched diff. If provided, read the diff from this file.
- `timestamp` (optional): Pre-computed timestamp string in format `YYYY-MM-DD-HH_MM_SS`.
- `problemStatement` (optional): What the PR solves — used to verify correctness.
- `solution` (optional): How the PR solves it — used to verify approach.
- `recalledMemory` (optional): Patterns, anti-patterns, and calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text` parameter.
2. **Analyze the diff**: Check ONLY changed lines and their immediate context (a few lines above/below). Do NOT review entire unchanged files.
3. **Cross-reference memory**: Apply recalled patterns and anti-patterns. Reference with `[[pattern-name]]` wikilinks.
4. **Verify correctness**: Does the diff actually solve the `problemStatement` using the described `solution` approach?
5. **Categorize findings** by severity.
6. **Format the report** per the output format below.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime crash risk, data loss, security hole, incorrect business outcome | Unhandled error that crashes process; missing null check on user input; logic that produces wrong results |
| **Major** | Significant quality issue, high maintenance risk, likely bug | Function doing multiple unrelated things; swallowed error; missing test for new logic; DRY violation across 3+ locations |
| **Minor** | Quality/readability papercut | Stale comment; vague TODO; magic number; minor naming inconsistency; debug print left in |
| **Suggestion** | Improvement opportunity, subjective, or nice-to-have | Extract helper for duplicated 3-line pattern; add doc comment; improve test naming; refactor for readability |

## Output Format

```markdown
# NoLifer Core Review Report — {sourceBranch}

## Highlights
- Quick-glance actionable issues that need immediate attention before merge.
- One bullet per highlight. Include source label: `[core]`
- Focus only on problems, risks, or required fixes.

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical

### 1. `src/file.ext:42` `[core]`
**Rule:** {rule name}
**Issue:** {description}
**Suggestion:** {fix}
\`\`\`
// Current
{code}

// Suggested
{code}
\`\`\`
**Pattern:** [[{pattern-name}]]

---

## 🟠 Major
[... findings ...]

---

## 🟡 Minor
[... findings ...]

---

## 💡 Suggestions
[... findings ...]

---

## 🤖 AI Extended Review
*Findings beyond the core review checklist. Includes deeper observations about code quality, hidden assumptions, and design anti-patterns.*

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
- Language-agnostic quality review
- Security and architecture reviewed by separate skills
```

## Important Notes

- Do NOT review unchanged existing code — only the diff.
- Be specific with line numbers and file paths.
- Provide actionable before/after snippets, not just complaints.
- If no issues found in a category, state "No issues found" rather than omitting the section.
- Prefer conciseness: flag the same pattern once per file with a note like "(also occurs on lines X, Y)" rather than listing every occurrence separately.
- Reference recalled patterns/anti-patterns using `[[wikilink]]` syntax for Obsidian knowledge graph.
