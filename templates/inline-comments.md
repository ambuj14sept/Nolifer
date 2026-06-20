# NoLifer Inline Comments — {sourceBranch}

> Line-by-line review comments. Each comment includes:
> - **Line number** and severity indicator
> - **What** the issue is
> - **Why** it matters / impact
> - **Fix** — concrete suggestion
> - **Tags** — source labels and pattern wikilinks

---

## {file-path-1}

- **L{line}** [🔴 Critical] {rule name} — {short description}
  - **What:** {what the issue is}
  - **Why:** {why it matters / impact}
  - **Fix:** {concrete fix suggestion with code}
  - **Tags:** `[security]` `[core]` `[[{anti-pattern-name}]]`

- **L{line}** [🟠 Major] {rule name} — {short description}
  - **What:** {what the issue is}
  - **Why:** {why it matters / impact}
  - **Fix:** {concrete fix suggestion}
  - **Tags:** `[architecture]`

- **L{line}** [🟡 Minor] {rule name} — {short description}
  - **What:** {what the issue is}
  - **Why:** {why it matters / impact}
  - **Fix:** {concrete fix suggestion}
  - **Tags:** `[rust]`

- **L{line}** [💡 Suggestion] {rule name} — {short description}
  - **What:** {what the issue is}
  - **Why:** {why it matters / impact}
  - **Fix:** {concrete fix suggestion}
  - **Tags:** `[core]`

---

## {file-path-2}

- **L{line}** [🔴 Critical] {rule name} — {short description}
  - **What:** {what the issue is}
  - **Why:** {why it matters / impact}
  - **Fix:** {concrete fix suggestion with code}
  - **Tags:** `[security]` `[[{pattern-name}]]`

---

## Summary

| Severity | Count |
|----------|-------|
| 🔴 Critical | X |
| 🟠 Major | X |
| 🟡 Minor | X |
| 💡 Suggestion | X |
| **Total** | **X** |
