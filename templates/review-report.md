# NoLifer Review Report — {sourceBranch}

## Problem Statement
{problemStatement}

## Solution Approach
{solution}

## Highlights
- Quick-glance actionable issues that need immediate attention before merge.
- One bullet per highlight. Include source label at end: e.g., `[security]`
- Focus only on problems, risks, or required fixes — do NOT summarize what changed.

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X
- Memory recalled: {N} patterns, {M} past reviews

---

## 🔴 Critical

### 1. `src/file.ext:42` `[security] [core]`
**Rule:** {rule name}
**Issue:** {description}
**Suggestion:** {fix}
```
// Current
{code}

// Suggested
{code}
```
**Pattern:** [[{pattern-name}]]

---

## 🟠 Major

### 2. `src/file.ext:87` `[architecture]`
**Rule:** {rule name}
**Issue:** {description}
**Suggestion:** {fix}
```
// Current
{code}

// Suggested
{code}
```

---

## 🟡 Minor

### 3. `src/file.ext:120` `[rust]`
**Rule:** {rule name}
**Issue:** {description}
**Suggestion:** {fix}

---

## 💡 Suggestions

### 4. `src/file.ext:145` `[core]`
**Rule:** {rule name}
**Issue:** {description}
**Suggestion:** {fix}

---

## 🤖 AI Extended Review
*Findings beyond the embedded review checklists. Includes architectural observations, code-smells, hidden coupling, and design anti-patterns detected during the broader scan.*

### 🔴 Critical
[Specific, actionable observation with rationale.]

### 🟠 Major
[Specific, actionable observation with rationale.]

### 🟡 Minor
[Specific, actionable observation with rationale.]

### 💡 Suggestions
[Specific, actionable observation with rationale.]

---

## Memory Context Applied
- **Patterns matched:** {list of patterns from memory that were applied}
- **Past reviews recalled:** {list of past reviews}
- **Calibrations applied:** {calibration notes applied}

## Notes
- Review used {🧠 Honcho (local) | 🧠 Honcho (LiteLLM) | 📁 File-based} for memory recall
- {N} language skills loaded: {list}
- Skill improvement: {no suggestions this run | see proposed changes}
