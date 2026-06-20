# Calibrations — Review Tuning History

> This file is part of NoLifer's **canonical memory** (Layer 1).
> Calibrations record false positives, false negatives, and over/under-flagged
> patterns. They tune future reviews to be more accurate.
>
> To contribute: edit this file and submit a PR. `git pull` to get updates.

---

## Calibration Format

Each calibration entry follows this structure:

```
### [Date] [Pattern/Anti-Pattern Name]
**Type:** False Positive | False Negative | Over-flagged | Under-flagged
**Context:** [When this occurs]
**Action:** [Suppress | Enhance | Refine]
**Description:** [What happened and what to do differently]
```

---

## Calibrations

### [2026-06-05] [[rust-unwrap-in-production]]
**Type:** False Positive
**Context:** `unwrap()` inside test code (`#[cfg(test)]` modules, `#[test]` functions)
**Action:** Suppress
**Description:** `unwrap()` in test code is acceptable — tests have known-safe inputs. Do NOT flag `unwrap()` inside test modules. Only flag in production code paths.

---

### [2026-06-05] [[haskell-partial-function]]
**Type:** False Positive
**Context:** `head` / `tail` inside QuickCheck properties with `NonEmpty` generator
**Action:** Suppress
**Description:** When the input is guaranteed non-empty by the test generator (e.g., `NonEmptyList`), partial functions are safe. Only flag in non-test code or when the non-empty guarantee isn't evident.

---

### [2026-06-05] [[rust-clone-on-copy]]
**Type:** Under-flagged
**Context:** `.clone()` on `Copy` types (u32, f64, bool, etc.)
**Action:** Enhance
**Description:** Reviewers were not consistently flagging `.clone()` on `Copy` types. This is always unnecessary — `Copy` types are copied automatically. Flag every occurrence.

---

### [2026-06-05] [[ts-any-type]]
**Type:** False Positive
**Context:** `any` in migration/legacy adapter files with `@ts-expect-error` comment
**Action:** Suppress
**Description:** Legacy migration code that's being gradually typed may use `any` temporarily. If the file has a `// TODO: remove any types` comment with a ticket link, suppress the finding.

---

### [2026-06-05] [[sql-non-sargable]]
**Type:** Over-flagged
**Context:** Small tables (< 1000 rows) where full scan is negligible
**Action:** Refine
**Description:** Non-SARGable queries on small lookup tables (e.g., `status_codes`, `config`) are acceptable. Only flag if the table is expected to grow large or if it's on a known large table.

---

### [2026-06-05] [[god-function]]
**Type:** False Positive
**Context:** Orchestration functions that purely compose focused helpers
**Action:** Suppress
**Description:** A function that only calls well-named helper functions in sequence is NOT a god function — it's an orchestrator. Flag only if the function inlines logic that belongs in helpers.

---

### [2026-06-05] [[stale-todo]]
**Type:** Under-flagged
**Context:** TODO comments without ticket references
**Action:** Enhance
**Description:** Any TODO/FIXME/HACK comment must reference a ticket (e.g., `// TODO(JIRA-1234): ...`). Flag all TODOs without ticket numbers, even in non-critical code.

---

## How to Add Calibrations

1. During a review, if NoLifer flags something that's actually correct:
   - Note the pattern/anti-pattern name
   - Add a calibration entry with type "False Positive"
2. During a review, if NoLifer misses something it should have caught:
   - Note which pattern/anti-pattern should have matched
   - Add a calibration entry with type "False Negative" or "Under-flagged"
3. During a review, if NoLifer is too noisy on a pattern:
   - Add a calibration entry with type "Over-flagged"
   - Specify the context where it should be suppressed

Calibrations are checked by the worker agents before reporting findings. If a calibration matches the context, the finding is suppressed or enhanced accordingly.
