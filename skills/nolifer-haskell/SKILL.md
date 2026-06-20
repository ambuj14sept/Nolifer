---
name: nolifer-haskell
description: Haskell-specific code review skill — partial functions, unsafe operations, resource safety, lazy I/O, Text vs String, strictness, type safety, monad transformers. Loaded when .hs files detected in diff.
---

# NoLifer Haskell Review Skill

## Objective

Review code diffs for Haskell-specific quality issues: partial function usage, unsafe operations, resource safety, lazy evaluation pitfalls, type safety, and idiomatic Haskell patterns.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.hs` files
- **Coverage**: All `.hs` files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)

## Review Areas

### 1. Partial Functions

Treat these as code smells in production code. They crash on edge cases.

**Flag always:**
- `head`, `tail`, `init`, `last` on lists
- `fromJust` on `Maybe`
- `read` without wrapping in `readMaybe`
- `!!` (indexing operator)
- `fromLeft`, `fromRight` without defaults
- `maximum`, `minimum` on empty structures

**Preferred alternatives:**
```haskell
-- BAD
let first = head list
let parsed = read userInput

-- GOOD
let first = listToMaybe list           -- returns Maybe a
let parsed = readMaybe userInput        -- returns Maybe a
let first = case list of (x:_) -> Just x; _ -> Nothing
```

**Exception allowed:** Inside test suites with statically-known non-empty lists.

### 2. Unsafe Operations

These break type safety guarantees. Require strong justification.

- `unsafePerformIO` — side effects hidden in pure code
- `unsafeCoerce` — bypasses type system entirely
- `accursedUnutterablePerformIO` — even worse than unsafePerformIO
- `unsafeDupablePerformIO` — thread-unsafe
- `unsafeInterleaveIO` — lazy I/O (see below)

**Always require `// SAFETY:` or `-- SAFETY:` comment explaining why unsafe is justified.**

### 3. Resource Safety

Resources must be released even if exceptions occur.

**Always use bracket pattern:**
```haskell
-- GOOD
withFile "data.txt" ReadMode $ \h -> do
  contents <- hGetContents h
  process contents

-- BAD — handle may leak on exception
h <- openFile "data.txt" ReadMode
contents <- hGetContents h
hClose h  -- May not run if exception!
```

**Required for:** File handles, network sockets, database connections, locks, memory-mapped files.

### 4. Lazy I/O

Dangerous in production — resource leaks and unpredictable execution order.

**Flag:** `readFile`, `hGetContents`, `unsafeInterleaveIO` in production paths.

**Prefer streaming libraries:**
- `conduit` — composable, deterministic resource management
- `pipes` — elegant, category-theory inspired
- `streaming` — simple, list-like interface
- `bytestring` streaming variants

### 5. String Types

Use `Text` for all production string handling.

```haskell
-- BAD
processName :: String -> String

-- GOOD
processName :: Text -> Text
```

**Rationale:** `String` is `[Char]` — linked list of characters. O(n) indexing, high memory overhead.

### 6. Strictness & Space Leaks

Use `!` (bang patterns) or `seq` to avoid space leaks in accumulators.

```haskell
-- MIGHT LEAK SPACE
sumList :: [Int] -> Int
sumList = foldr (+) 0

-- STRICT, NO LEAK
sumList :: [Int] -> Int
sumList = foldl' (+) 0
```

Flag:
- `foldr` when `foldl'` would be more appropriate
- Missing bang patterns on accumulator parameters
- Builder/thunk accumulation without forced evaluation

### 7. Type Safety

- **Newtype derivation**: Derive typeclass instances through newtypes to avoid orphan instances
- **Type applications**: Use `TypeApplications` for clarity when polymorphic functions are ambiguous
- **Avoid `Typeable`/`Dynamic`** unless at serialization boundary
- **Stringly typed**: Don't use `String`/`Text` for things that should be types

```haskell
-- BAD — boolean blindness
sendNotification :: Bool -> Message -> IO ()

-- GOOD — self-documenting
data NotificationPriority = Normal | Urgent
sendNotification :: NotificationPriority -> Message -> IO ()
```

### 8. Error Handling

**Prefer explicit errors:**
```haskell
-- GOOD
findUser :: UserId -> IO (Either UserError User)

-- LESS GOOD — exceptions for expected cases
findUser :: UserId -> IO User
```

**Exception hierarchy:**
```haskell
data AppException
  = ValidationError Text
  | NotFoundError EntityType EntityId
  | ConflictError Text
  | ExternalServiceError ServiceName Text
  deriving (Show, Exception)
```

**Monad error handling:** Be consistent — EitherT/ExceptT or Flow pattern (EulerHS).

### 9. Module Organization

**Export lists** — always use explicit exports:
```haskell
module MyModule
  ( publicFunction1
  , publicFunction2
  , PublicType(..)
  ) where
```

**Import style:**
```haskell
-- GOOD
import qualified Data.Text as T
import Data.Text (Text, pack, unpack)

-- AVOID in production
import Data.List.*  -- Wildcard imports obscure origin
```

**Module naming** — follow hierarchical naming:
```
App.*       → Application entry points, server setup
Product.*   → Business logic, use cases
Service.*   → External integrations, infrastructure
Storage.*   → Database queries, persistence
Types.*     → Domain types, API contracts
Utils.*     → Shared utilities, pure functions
```

### 10. Performance

- **Fusion**: Enable list fusion with `-O2`. Write fusible code: `sum . map (*2) . filter odd`
- **Boxed vs Unboxed**: Use unboxed types (`Int#`, `Double#`) only in tight inner loops
- **Strict data fields**: Use `!` in data definitions for fields that should be strict
- ** unfoldr/scanl'**: Prefer strict scans over lazy accumulation

### 11. GHC Warnings

Flag if the diff would trigger warnings that should be errors in CI:
```
-Wall -Wcompat -Widentities -Wincomplete-record-updates
-Wincomplete-uni-patterns -Wmissing-export-lists
-Wmissing-home-modules -Wpartial-fields -Wredundant-constraints -Werror
```

### 12. Testing

- **Property-based testing**: QuickCheck for invariant testing
- **Golden tests**: For output that shouldn't change arbitrarily
- **Unit test structure**: `describe`/`context`/`it` pattern with clear "when X" scenarios

### 13. Documentation

- **Haddock**: Document exported functions with `-- |` doc comments
- **Examples**: Include `>>>` examples in Haddock
- **README**: Complex modules should have purpose statement, usage, known limitations

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter to Haskell files**: Only analyze `.hs` files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled Haskell patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime crash risk, resource leak, type safety violation | `head`/`fromJust` in production; `unsafePerformIO` without justification; resource leak (missing bracket); `unsafeCoerce` |
| **Major** | Significant quality/maintainability issue | `String` instead of `Text`; wildcard imports; missing export lists; space leak from lazy foldr; `read` without `readMaybe` |
| **Minor** | Quality/readability papercut | Stale Haddock comment; missing type application for clarity; inconsistent import style; missing bang pattern on accumulator |
| **Suggestion** | Improvement opportunity | Extract helper for duplicated pattern; add QuickCheck property test; use `NonEmpty` instead of `[a]` with head; add strictness annotation |

## Output Format

```markdown
# NoLifer Haskell Review Report — {sourceBranch}

## Highlights
- Quick-glance Haskell quality issues that need immediate attention before merge.
- Include source label: `[haskell]`

## Summary
- Total findings: X
- Critical: X | Major: X | Minor: X | Suggestions: X
- Files reviewed: X

---

## 🔴 Critical

### 1. `src/Module.hs:42` `[haskell]`
**Rule:** Avoid partial functions in production code
**Issue:** `head listOfUsers` will crash on empty list
**Suggestion:** Use `listToMaybe` or pattern match
\`\`\`haskell
-- Current
let firstUser = head listOfUsers

-- Suggested
case listOfUsers of
  (firstUser:_) -> process firstUser
  [] -> throwError NoUsersError
\`\`\`
**Pattern:** [[haskell-partial-function]]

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

## Notes
- Haskell-specific quality review only
```

## Important Notes

- Do NOT review unchanged existing code — only the diff.
- Do NOT flag business logic or security — those are handled by other skills.
- Be specific with line numbers and file paths.
- Provide actionable before/after snippets.
- If no issues found in a category, state "No issues found".
- Reference Haskell patterns using `[[wikilink]]` syntax.
