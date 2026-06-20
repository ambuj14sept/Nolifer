# NoLifer

> Language-agnostic code reviewer with persistent memory. Runs parallel reviews across core, security, architecture, and language-specific dimensions. Produces dual output: severity-categorized report + line-by-line inline comments.

## Quick Start (3 Steps)

```bash
# 1. Clone
git clone https://github.com/ambujkumar/nolifer.git ~/.nolifer/repo

# 2. Install
bash ~/.nolifer/repo/install.sh

# 3. Review
nolifer review
```

That's it. The installer handles everything — agent registration, embedding setup, vault creation.

---

## What NoLifer Does

```
You: "nolifer review"

NoLifer:
  1. Asks 4 questions: source branch, target branch, what problem, what solution
  2. Recalls past reviews and patterns from memory
  3. Fetches the diff
  4. Detects languages in the diff
  5. Spawns parallel review workers (core + security + architecture + per-language)
  6. Deduplicates findings
  7. Produces two files:
     → review-report.md    (severity-categorized, deduplicated, labeled)
     → inline-comments.md  (line-by-line: file:line, severity, what/why/fix)
  8. Persists findings to memory for future recall
  9. Offers to improve review rules based on your feedback
```

---

## Seamless Integration

NoLifer integrates with [opencode](https://opencode.ai) — an open-source AI coding agent. If you already use opencode, NoLifer is just another agent.

### Option A: Fresh Install (No opencode yet)

```bash
# 1. Install opencode
#    macOS:  brew install opencode-ai/tap/opencode
#    Linux:  curl -fsSL https://opencode.ai/install | bash
#    See:    https://opencode.ai/docs/install/

# 2. Clone NoLifer
git clone https://github.com/ambujkumar/nolifer.git ~/.nolifer/repo

# 3. Run installer (handles everything else)
bash ~/.nolifer/repo/install.sh

# 4. Review your code
cd your-project
nolifer review
```

### Option B: Already Using opencode

```bash
# 1. Clone NoLifer
git clone https://github.com/ambujkumar/nolifer.git ~/.nolifer/repo

# 2. Run installer
bash ~/.nolifer/repo/install.sh

# The installer will:
#   - Copy agents/nolifer.md and agents/nolifer-worker.md to ~/.config/opencode/agents/
#   - Register skills path in your opencode config
#   - Set up embeddings (interactive — local, litellm, or skip)
#   - Create your personal vault at ~/.nolifer/vault/

# 3. Review
cd your-project
nolifer review
# or directly:
opencode --agent nolifer
```

### Option C: Manual (Just the agents, no memory)

If you only want the review agents without the memory/embedding system:

```bash
# Copy agents manually
cp agents/nolifer.md ~/.config/opencode/agents/
cp agents/nolifer-worker.md ~/.config/opencode/agents/

# Skills will be auto-discovered if you add the skills path to your opencode.json:
# "skills": { "paths": ["~/.nolifer/repo/skills"] }
```

---

## Embedding Setup (Memory System)

NoLifer has a 3-layer memory system. The embedding layer is optional — NoLifer works without it (file-based memory), but semantic search is better with embeddings.

### Three Options

| Option | How | Network | Cost | Quality |
|--------|-----|---------|------|---------|
| **Local** | Download a model, run local server | None (after download) | Free | Best |
| **LiteLLM** | Use embedding model on your proxy | Required | Free (self-hosted) | Good |
| **Skip** | File-based memory only | None | Free | Basic (grep) |

### Local Embedding (Recommended)

Self-hosted sentence-transformers model. No network dependency after install, no API costs, works offline.

```bash
nolifer honcho setup
# Choose option 1 (LOCAL)
# Pick a model tier:
#   1. nomic-ai/nomic-embed-text-v1.5  (550MB, 768 dims, 8K context) ← Recommended
#   2. BAAI/bge-small-en-v1.5          (130MB, 384 dims, 512 context) ← Lightweight
#   3. BAAI/bge-large-en-v1.5          (1.3GB, 1024 dims, 512 context) ← Max quality
```

The setup script:
- Downloads the model via `sentence-transformers` (cached in `~/.cache/huggingface/`)
- Starts a local FastAPI embedding server on `localhost:8082`
- Installs as a system service (launchd on macOS, systemd on Linux) — auto-starts on boot
- Tests the endpoint
- Writes resolved config to `~/.nolifer/.env`

### LiteLLM Proxy

Use an embedding model on your LiteLLM proxy. No local resources needed.

```bash
nolifer honcho setup
# Choose option 2 (LITELLM)
# The script will probe your proxy for available embedding models
# and let you pick a working one.
```

The setup script probes for:
- `embed-marqo-ecommerce-b` — works but e-commerce domain (poor for code)
- `gemini-embedding-001` — general-purpose (may have spend limit)
- `text-embedding-005` — general-purpose (may not have access)
- `nomic-embed-text-v1.5` — general-purpose (if team hosts it)

### Skip (File-Based Only)

```bash
nolifer honcho setup
# Choose option 3 (SKIP)
```

NoLifer uses grep/glob to search the vault. Still functional — just no semantic search.

### Switching Backends

```bash
nolifer honcho switch     # Re-runs setup wizard
nolifer honcho migrate    # Re-indexes pgvector after model change
```

### Verify Your Setup

```bash
nolifer honcho status     # Quick status
nolifer honcho health     # Full health check
```

---

## Three-Layer Memory Architecture

```
┌─────────────────────────────────────────────────────────────┐
│ LAYER 1: CANONICAL (GitHub Repo — Shared, PR-able)         │
│                                                             │
│  skills/*/SKILL.md     → Review rules per language          │
│  memory/patterns.md    → Known good patterns                │
│  memory/anti-patterns.md → Known bad patterns               │
│  memory/calibrations.md → False positive/negative log      │
│                                                             │
│  → git pull to get updates                                  │
│  → PR to contribute new patterns/rules                      │
├─────────────────────────────────────────────────────────────┤
│ LAYER 2: PERSONAL (Local — ~/.nolifer/vault/)              │
│                                                             │
│  vault/MEMORY.md       → Personal review memory             │
│  vault/USER.md         → Personal preferences               │
│  vault/reviews/*.md    → Past review records                │
│                                                             │
│  → Gitignored, never shared                                 │
├─────────────────────────────────────────────────────────────┤
│ LAYER 3: HONCHO (Optional — Semantic Enhancement)         │
│                                                             │
│  PostgreSQL + pgvector → Vector index over vault           │
│                                                             │
│  → Auto-detected at setup                                   │
│  → Dual-writes: always syncs back to vault (markdown)       │
│  → If unavailable: falls back to Layer 1+2 (file-based)     │
└─────────────────────────────────────────────────────────────┘
```

**Source of truth is ALWAYS the Obsidian vault (markdown files).** Honcho's pgvector is just a search index — it can be rebuilt from files at any time.

---

## Review Skills

### Universal (always loaded)

| Skill | Focus |
|-------|-------|
| `nolifer-core-review` | Code quality, correctness, maintainability, testing, error handling |
| `nolifer-security` | OWASP Top 10, injection, XSS, auth, secrets, crypto, race conditions |
| `nolifer-architecture` | Module coherence, coupling, DRY, flow redundancy, transactional boundaries |

### Language-Specific (loaded based on diff)

| Skill | Languages | Key Checks |
|-------|-----------|------------|
| `nolifer-rust` | `.rs` | unwrap/expect, ownership, async safety, lifetimes, Send/Sync |
| `nolifer-haskell` | `.hs` | Partial functions, unsafe, lazy I/O, Text vs String, strictness |
| `nolifer-typescript` | `.ts`, `.tsx`, `.js` | any type, null safety, promises, async/await, React patterns |
| `nolifer-python` | `.py` | Type hints, mutable defaults, exception handling, async safety |
| `nolifer-go` | `.go` | Error checking, goroutine leaks, defer, context, interfaces |
| `nolifer-java` | `.java`, `.kt` | Null safety, resource management, exceptions, concurrency |
| `nolifer-sql` | `.sql` + embedded | Parameterization, transactions, N+1, SARGable, migration safety |

### Self-Improving Skills

After each review, NoLifer asks:

> **Would you like to suggest improvements to the review rules?**

If yes, it proposes edits to the relevant `SKILL.md` as a diff. You confirm → it applies. Over time, the skills get better for your specific codebase.

---

## Output Format

### review-report.md

```markdown
# NoLifer Review Report — feature/payment-flow

## Problem Statement
Implement payment processing with idempotency support.

## Solution Approach
Added PaymentCore orchestrator with Redis SETNX idempotency.

## Highlights
- 🔴 SQL injection risk in payment query [security] [sql]
- 🔴 Missing idempotency check before wallet debit [architecture]
- 🟡 Unnecessary clone of payment model [rust]

## Summary
- Total findings: 7
- Critical: 2 | Major: 3 | Minor: 1 | Suggestions: 1

## 🔴 Critical
### 1. `src/api/handler.rs:142` `[security] [core]`
**Rule:** SQL Injection — string concatenation with user input
**Issue:** format!("SELECT * FROM payments WHERE id = {}", payment_id)
**Suggestion:** Use parameterized queries
**Pattern:** [[sql-injection-risk]]
```

### inline-comments.md

```markdown
# NoLifer Inline Comments — feature/payment-flow

## src/api/handler.rs

- **L142** [🔴 Critical] SQL injection — string concatenation with user input
  - **What:** format!() builds SQL with unsanitized input
  - **Why:** Attacker can inject arbitrary SQL — full DB compromise
  - **Fix:** sqlx::query("... WHERE id = $1").bind(payment_id)
  - **Tags:** `[security]` `[sql]` `[[sql-injection-risk]]`
```

---

## CLI Commands

```bash
nolifer honcho setup      # Interactive embedding + Honcho setup wizard
nolifer honcho start      # Start embedding server (if local)
nolifer honcho stop       # Stop embedding server
nolifer honcho status     # Show: backend mode, model, dims, server status
nolifer honcho migrate    # Re-index pgvector after model change
nolifer honcho switch     # Switch between local/litellm/none
nolifer honcho recall     # Semantic search over vault
nolifer honcho health     # Full health check
nolifer review            # Trigger a code review
nolifer version           # Print version
```

---

## Project Structure

```
nolifer/
├── agents/
│   ├── nolifer.md            # Coordinator agent (collects inputs, spawns workers)
│   └── nolifer-worker.md     # Worker agent (loads skill, analyzes diff)
├── skills/
│   ├── nolifer-core-review/  # Universal quality review
│   ├── nolifer-security/     # Security review
│   ├── nolifer-architecture/ # Architecture review
│   ├── nolifer-rust/         # Rust-specific
│   ├── nolifer-haskell/      # Haskell-specific
│   ├── nolifer-typescript/   # TypeScript/JS-specific
│   ├── nolifer-python/       # Python-specific
│   ├── nolifer-go/           # Go-specific
│   ├── nolifer-java/         # Java/Kotlin-specific
│   └── nolifer-sql/          # SQL-specific
├── memory/
│   ├── patterns.md           # Known good patterns (wikilinks)
│   ├── anti-patterns.md      # Known bad patterns (wikilinks)
│   ├── calibrations.md       # Review tuning history
│   └── graph.json            # Knowledge graph structure
├── templates/
│   ├── MEMORY.template.md    # Personal memory template
│   ├── USER.template.md      # User preferences template
│   ├── review-report.md      # Review report output template
│   ├── inline-comments.md    # Inline comments output template
│   └── project-context.md     # Project context template
├── honcho-bridge/
│   ├── embedding_server.py   # Local FastAPI embedding server
│   ├── setup_embeds.sh       # Interactive embedding setup wizard
│   ├── detect_litellm_embeds.py  # LiteLLM proxy embedding probe
│   ├── migrate.py            # Re-index pgvector after model change
│   ├── health-check.sh       # System health check
│   ├── env.template          # .env template
│   ├── requirements.txt      # Python deps (local mode)
│   ├── honcho-mcp-config.json  # Honcho MCP config
│   ├── launchd/              # macOS auto-start service
│   └── systemd/              # Linux auto-start service
├── bin/
│   └── nolifer               # CLI script
├── install.sh                # One-command installer
├── opencode.json.example     # Example opencode config
├── LICENSE                   # MIT
└── README.md                 # This file
```

---

## Contributing

### Add a New Language Skill

1. Create `skills/nolifer-{language}/SKILL.md`
2. Follow the frontmatter format:
   ```yaml
   ---
   name: nolifer-{language}
   description: {Language}-specific code review skill — {key checks}. Loaded when .{ext} files detected.
   ---
   ```
3. Add review areas, severity definitions, output format
4. Add patterns to `memory/patterns.md` and `memory/anti-patterns.md`
5. Update `memory/graph.json` with new nodes/edges
6. Submit a PR

### Improve Existing Skills

1. Run a review: `nolifer review`
2. When asked "Would you like to suggest improvements?" → say yes
3. NoLifer proposes edits as a diff
4. Confirm → applies to your local skill file
5. If the improvement is universally useful → submit a PR

### Add Patterns/Anti-Patterns

Edit `memory/patterns.md` or `memory/anti-patterns.md` and submit a PR. Use `[[wikilink]]` syntax for cross-references. Update `memory/graph.json` with the new nodes/edges.

### Add Calibrations

If NoLifer produces false positives or misses things, add a calibration entry to `memory/calibrations.md`. This tunes future reviews.

---

## Requirements

- **opencode** — AI coding agent (NoLifer runs as an agent)
- **git** — for fetching diffs
- **Python 3.11+** — only needed for local embedding server and Honcho
- **PostgreSQL 15+ with pgvector** — only needed for Honcho (optional)
- **No Docker required** — native install only
- **No external API keys** — uses your existing LiteLLM proxy (if you have one)

---

## License

MIT — see [LICENSE](LICENSE)

---

## Acknowledgments

- [opencode](https://opencode.ai) — the AI coding agent framework NoLifer runs on
- [Honcho](https://github.com/plastic-labs/honcho) — dialectic memory system (optional integration)
- [sentence-transformers](https://www.sbert.net/) — local embedding models
- [nomic-embed-text](https://huggingface.co/nomic-ai/nomic-embed-text-v1.5) — recommended embedding model
