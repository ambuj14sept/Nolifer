---
name: nolifer-python
description: Python-specific code review skill — type hints, mutable default args, exception specificity, resource management, async safety, import hygiene. Loaded when .py files detected in diff.
---

# NoLifer Python Review Skill

## Objective

Review code diffs for Python-specific quality issues: type hint usage, exception handling, resource management, async correctness, and idiomatic Python patterns.

## Scope

- **Review ONLY the diff** — analyze only new/changed `.py` files
- **Coverage**: All Python files in the diff
- **Excluded**: Universal quality (core-review), security (security skill), architecture (architecture skill)

## Review Areas

### 1. Type Hints

- **Missing type hints**: Public functions should have type annotations on parameters and return types.
- **`Any` type**: Treat as technical debt — flag and request justification.
- **`Optional[T]` vs `T | None`**: Be consistent with the project's style (Python 3.10+ uses `T | None`).
- **`dict` without type params**: Use `dict[str, User]` not bare `dict`.
- **`list` without type params**: Use `list[str]` not bare `list`.
- **Missing return type**: Even `-> None` should be explicit for public functions.

```python
# BAD
def process(data):
    result = transform(data)
    return result

# GOOD
def process(data: UserData) -> ProcessedResult:
    result = transform(data)
    return result
```

### 2. Mutable Default Arguments

A classic Python gotcha — mutable defaults are created once and shared across all calls.

```python
# CRITICAL — list is shared across all calls!
def add_item(item, items=[]):
    items.append(item)
    return items

# GOOD
def add_item(item, items: list[str] | None = None) -> list[str]:
    if items is None:
        items = []
    items.append(item)
    return items
```

Flag: `def f(x=[])`, `def f(x={})`, `def f(x=set())`

### 3. Exception Handling

- **Bare `except:`**: Catches everything including `KeyboardInterrupt` and `SystemExit`. Always specify exception types.
- **`except Exception:`**: Better than bare, but still too broad — prefer specific exceptions.
- **Silent swallowing**: `except Exception: pass` — hides bugs.
- **Missing context**: `raise Exception("error")` instead of custom exception types.
- **`raise` vs `raise e`**: Use bare `raise` to preserve traceback.

```python
# BAD
try:
    process(data)
except:
    pass  # Silently swallows everything

# GOOD
try:
    process(data)
except ValidationError as e:
    logger.warning("Validation failed", extra={"error": str(e)})
    raise  # Preserve traceback
except DatabaseError as e:
    logger.error("Database error", extra={"error": str(e)})
    raise ServiceError("Failed to process") from e
```

### 4. Resource Management

- **Context managers**: Use `with` for files, connections, locks, sessions. Always.
- **Missing `__enter__`/`__exit__`**: Custom resource classes should implement context manager protocol.
- **`finally` blocks**: For cleanup when context managers aren't available.
- **`contextlib.suppress`**: For intentionally ignoring specific exceptions.

```python
# BAD — resource may leak on exception
f = open("data.txt")
data = f.read()
f.close()

# GOOD
with open("data.txt") as f:
    data = f.read()
```

### 5. Async Safety

- **Blocking calls in async functions**: `time.sleep()`, `requests.get()`, synchronous file I/O in `async def` — blocks the event loop.
- **Missing `await`**: Coroutine not awaited — creates a coroutine object that's never executed.
- **`asyncio.gather`**: For parallel async operations instead of sequential `await`.
- **Mixed sync/async**: Calling sync functions from async without `run_in_executor`.
- **Deadlocks**: `await` on a lock held by the same coroutine.

```python
# CRITICAL — blocks event loop!
async def fetch_data():
    time.sleep(5)  # Blocks ALL coroutines
    return data

# GOOD
async def fetch_data():
    await asyncio.sleep(5)  # Non-blocking
    return data

# ALSO GOOD — for truly blocking operations
async def fetch_data():
    return await loop.run_in_executor(None, blocking_fetch)
```

### 6. Import Hygiene

- **Wildcard imports**: `from module import *` — pollutes namespace, hides origins.
- **Circular imports**: Modules importing each other directly or transitively.
- **Unused imports**: Should be caught by linter, but flag if present.
- **Import ordering**: Standard library → third-party → local (PEP 8 / isort convention).
- **`__init__.py` bloat**: Re-exports that create import cycles.

```python
# BAD
from os import *
from sys import *
path = getcwd()  # Where does this come from?

# GOOD
import os
import sys
path = os.getcwd()
```

### 7. Pythonic Patterns

- **List comprehensions** over manual `for` loops with `.append()`:
  ```python
  # BAD
  result = []
  for x in items:
      if x.is_valid():
          result.append(x.value)

  # GOOD
  result = [x.value for x in items if x.is_valid()]
  ```
- **`enumerate()`** over manual index tracking:
  ```python
  # BAD
  i = 0
  for item in items:
      print(i, item)
      i += 1

  # GOOD
  for i, item in enumerate(items):
      print(i, item)
  ```
- **`zip()`** for parallel iteration
- **`dict.get(key, default)`** over `if key in dict: ... else: ...`
- **f-strings** over `.format()` or `%` formatting
- **`dataclasses`** or `pydantic` for data containers instead of plain classes

### 8. Naming Conventions (PEP 8)

- **Functions/variables**: `snake_case`
- **Classes**: `PascalCase`
- **Constants**: `SCREAMING_SNAKE_CASE`
- **Private**: `_prefix` for internal, `__prefix` for name mangling
- **Dunder methods**: Don't invent custom `__special__` names

### 9. Mutable/Immutable Gotchas

- **Tuple of mutables**: `(list1, list2)` — the lists inside can still be mutated.
- **Class-level mutables**: Shared across all instances — same as mutable default args.
- **Shallow vs deep copy**: `copy.copy()` vs `copy.deepcopy()` — know the difference.

```python
# BAD — class-level mutable shared across instances
class Config:
    defaults = []  # Shared!
    def add_default(self, item):
        self.defaults.append(item)  # Modifies shared list!

# GOOD
class Config:
    def __init__(self):
        self.defaults = []  # Per-instance
```

### 10. Decorators

- **Missing `functools.wraps`**: Decorators that don't preserve metadata of wrapped function.
- **Side effects in decorators**: Decorators that execute code at import time.
- **Class decorators without `__call__`**: Missing `__call__` method.

```python
# BAD
def log_function(func):
    def wrapper(*args, **kwargs):
        print(f"Calling {func.__name__}")
        return func(*args, **kwargs)
    return wrapper  # Loses __name__, __doc__, etc.

# GOOD
import functools
def log_function(func):
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        print(f"Calling {func.__name__}")
        return func(*args, **kwargs)
    return wrapper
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
2. **Filter to Python files**: Only analyze `.py` files.
3. **Analyze the diff**: Check ONLY changed lines and immediate context.
4. **Cross-reference memory**: Apply recalled Python patterns/anti-patterns.
5. **Categorize findings** by severity.
6. **Format the report** per the output format.
7. **Save the report** to the specified `output_path`.

## Severity Definitions

| Severity | Definition | Examples |
|----------|-----------|----------|
| **Critical** | Runtime crash, data corruption, security issue | Mutable default argument in shared function; blocking call in async; bare `except:` hiding critical errors; missing resource cleanup |
| **Major** | Significant quality/maintainability issue | Missing type hints on public API; `Any` in function signature; `from x import *`; class-level mutable shared across instances; missing `functools.wraps` |
| **Minor** | Quality/readability papercut | `print()` left in code; missing f-string usage; non-PEP8 naming; unnecessary list comprehension; bare `except Exception` |
| **Suggestion** | Improvement opportunity | Use `dataclass` instead of plain class; use `pydantic` for validation; add type hints to private functions; use `pathlib` over `os.path` |

## Output Format

```markdown
# NoLifer Python Review Report — {sourceBranch}

## Highlights
- Quick-glance Python quality issues that need immediate attention before merge.
- Include source label: `[python]`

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
- Python-specific quality review only
```
