---
name: nolifer-typescript
description: TypeScript/JavaScript-specific code review skill — any usage, null safety, promises, async/await, immutability, type exports, floating promises. Loaded when .ts/.tsx/.js/.jsx files detected in diff.
---

# NoLifer TypeScript Review Skill

## Objective

Review code diffs for TypeScript/JavaScript-specific quality issues: type safety, null handling, promise handling, async patterns, immutability, and idiomatic TS/JS patterns.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.ts`, `.tsx`, `.js`, `.jsx` files
- **Coverage**: All TypeScript/JavaScript files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)

## Review Areas

### 1. Type Safety

- **`any`**: Treat as technical debt — justify each occurrence. Flag `any` in function signatures, return types, and variable declarations.
- **`as` casts**: Type assertions bypass the type system. Flag `as any`, `as unknown as X`, and unjustified casts.
- **`@ts-ignore` / `@ts-expect-error`**: Suppresses errors. Flag unless accompanied by a comment explaining why.
- **Non-null assertion `!`**: Can cause runtime errors. Flag `obj!.property` in non-obvious cases.
- **Missing return types**: Exported functions should have explicit return types.
- **`unknown` vs `any`**: Prefer `unknown` for truly unknown types — it forces type checking before use.

```typescript
// BAD
function process(data: any) {  // No type safety
  return data.users.map((u: any) => u.name);  // No type safety
}

// GOOD
interface UserData {
  users: Array<{ name: string }>;
}
function process(data: UserData): string[] {
  return data.users.map(u => u.name);
}
```

### 2. Null Safety

- **`strictNullChecks`**: Should be enabled. Flag code that assumes non-null without checks.
- **Optional chaining `?.`**: Use instead of manual null checks.
- **Nullish coalescing `??`**: Use instead of `||` for null/undefined defaults (since `||` catches falsy values like `0`, `""`).
- **Unchecked null access**: Accessing `.property` on potentially null/undefined without `?.`

```typescript
// BAD
const name = user.profile.name;  // Crashes if profile is null

// GOOD
const name = user.profile?.name ?? "Unknown";
```

### 3. Promise & Async Handling

- **Floating promises**: Promises not awaited or `.catch()`-ed — silent failures.
- **Unhandled rejections**: Missing `.catch()` or `try/catch` around `await`.
- **Callback pyramids**: Should use `async/await` instead of nested `.then()`.
- **`Promise.all` / `Promise.allSettled`**: For parallel async operations instead of sequential `await`.
- **Race conditions**: Multiple async operations mutating shared state.

```typescript
// BAD — floating promise, no error handling
fetchData().then(data => process(data));  // If this rejects, it's silently lost

// GOOD — proper async/await with error handling
try {
  const data = await fetchData();
  process(data);
} catch (error) {
  logger.error("Failed to fetch data", { error });
  throw error;
}
```

### 4. Immutability

- **`const` over `let`**: Use `const` by default, `let` only when reassignment is needed.
- **`readonly`**: Use `readonly` for properties that shouldn't change.
- **`ReadonlyArray<T>`**: Use `readonly T[]` for arrays that shouldn't be mutated.
- **Spread vs mutation**: Prefer `{ ...obj, key: value }` over `obj.key = value`.
- **`Object.freeze`**: For objects that should be truly immutable.

```typescript
// BAD
let config = { retries: 3 };
config.retries = 5;  // Mutation

// GOOD
const config = { retries: 3 };
const updatedConfig = { ...config, retries: 5 };
```

### 5. Module Design

- **Named exports over default exports**: Named exports are more refactorable and discoverable.
- **Barrel files**: `index.ts` re-exports — flag if they create circular dependencies.
- **Side effects in modules**: Flag modules that execute code on import (except registration).
- **Dynamic imports**: `import()` for code splitting — flag if used incorrectly.

### 6. Type Definitions

- **Missing interface/type exports**: Types used across modules should be exported.
- **`interface` vs `type`**: Use `interface` for object shapes (extensible), `type` for unions/intersections.
- **Discriminated unions**: Use for state machines and variants instead of optional properties.
- **`enum` vs union types**: Prefer union types `type Status = 'active' | 'inactive'` over enums for simplicity.

```typescript
// BAD — loose optional properties
interface User {
  id: string;
  name?: string;        // might exist
  email?: string;        // might exist
  isVerified?: boolean;  // might exist
}

// GOOD — discriminated union
type User =
  | { status: 'unverified'; id: string; name: string }
  | { status: 'verified'; id: string; name: string; email: string; isVerified: true };
```

### 7. React-Specific (if .tsx files)

- **Missing `useMemo`/`useCallback`**: For expensive computations or stable references passed to memoized children.
- **Excessive `useMemo`/`useCallback`**: Don't wrap trivial values — the hook overhead isn't worth it.
- **Effect dependencies**: Missing or extra deps in `useEffect`/`useMemo`/`useCallback`.
- **State updates**: Don't mutate state directly — always create new objects/arrays.
- **Key props**: Missing `key` in list rendering, or using array index as key.
- **Prop drilling**: More than 2-3 levels of prop passing → consider context or state management.

### 8. Code Hygiene

- **`console.log`/`debugger`**: Left in committed code.
- **Unused imports/variables**: Should be caught by linter, but flag if present.
- **`var` declarations**: Should always be `const` or `let`.
- **`==` vs `===`**: Always use `===` for strict equality.
- **`null` vs `undefined`**: Be consistent — `undefined` for "not set", `null` for "intentionally empty".

### 9. Error Handling

- **Generic `catch (e)`**: Catching `Error` without specific handling.
- **Error wrapping**: Wrap errors with context instead of re-throwing raw.
- **Custom error classes**: For domain-specific errors instead of `new Error("message")`.
- **Error boundaries**: React — missing error boundaries around risky components.

```typescript
// BAD
catch (e) {
  console.error(e);
}

// GOOD
catch (error) {
  if (error instanceof ValidationError) {
    return { status: 400, body: error.details };
  }
  logger.error("Unexpected error in handler", { error });
  throw new AppError("Handler failed", { cause: error });
}
```

## Parameters

- `diff_text` (optional): Diff text provided directly.
- `diff_path` (optional): Path to diff file.
- `timestamp` (optional): Pre-computed timestamp.
- `problemStatement` (optional): What the PR solves.
- `solution` (optional): How the PR solves it.
- `recalledMemory` (optional): Patterns, anti-patterns, calibrations from memory.

## Steps

1. **Get the diff**: Read from `diff_path` or `diff_text`.
2. **Filter to TS/JS files**: Only analyze `.ts`, `.tsx`, `.js`, `.jsx` files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled TS/JS patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime crash risk, silent data loss, security issue from type unsafety | Floating promise with no error handling; `any` in security-critical path; unhandled null causing crash; mutation of React state |
| **Major** | Significant type safety violation, maintainability issue | `any` in function signature; `as any` cast; missing return types on exported functions; `==` instead of `===`; callback pyramid |
| **Minor** | Quality/readability papercut | `console.log` left in; `var` instead of `const`/`let`; missing `readonly`; excessive `useMemo`; using index as React key |
| **Suggestion** | Improvement opportunity | Use discriminated union; extract reusable type; add `useCallback` for stable reference; prefer named export |

## Output Format

```markdown
# NoLifer TypeScript Review Report — {sourceBranch}

## Highlights
- Quick-glance TS/JS quality issues that need immediate attention before merge.
- Include source label: `[typescript]`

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
- TypeScript/JavaScript-specific quality review only
```
