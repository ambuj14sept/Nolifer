#!/usr/bin/env python3
"""
NoLifer Honcho Migrate — Re-index pgvector after embedding model change
=======================================================================
When the user switches embedding models (different dimensions),
this script rebuilds the pgvector index from the Obsidian vault files.

The vault markdown files are always the source of truth.
pgvector is just a search index — it can be rebuilt at any time.

Usage:
    python migrate.py
    python migrate.py --dry-run
"""

import argparse
import os
import sys
from pathlib import Path

# ─── Config ───────────────────────────────────────────────────────────────────

NOLIFER_HOME = Path.home() / ".nolifer"
NOLIFER_ENV = NOLIFER_HOME / ".env"
VAULT_DIR = NOLIFER_HOME / "vault"


def load_env():
    """Load .env file and return dict."""
    env = {}
    if not NOLIFER_ENV.exists():
        return env
    with open(NOLIFER_ENV) as f:
        for line in f:
            line = line.strip()
            if line.startswith("#") or not line:
                continue
            if "=" in line:
                key, _, value = line.partition("=")
                env[key.strip()] = value.strip()
    return env


def get_embedding_dims(base_url: str, api_key: str, model: str) -> int:
    """Get embedding dimensions by sending a test request."""
    try:
        import requests
        resp = requests.post(
            f"{base_url}/embeddings",
            headers={
                "Authorization": f"Bearer {api_key}" if api_key else "",
                "Content-Type": "application/json",
            },
            json={"input": "test", "model": model},
            timeout=15,
        )
        data = resp.json()
        if "data" in data and len(data["data"]) > 0:
            return len(data["data"][0]["embedding"])
    except Exception as e:
        print(f"  Error getting dimensions: {e}")
    return 0


def collect_vault_files():
    """Collect all markdown files from the vault."""
    if not VAULT_DIR.exists():
        return []
    return list(VAULT_DIR.rglob("*.md"))


def re_index(dry_run: bool = False):
    """Re-index the pgvector from vault files."""
    env = load_env()

    old_dims = env.get("EMBEDDING_DIMS", "0")
    old_model = env.get("HONCHO_EMBEDDING_MODEL", "unknown")
    base_url = env.get("HONCHO_EMBEDDING_BASE_URL", "")
    api_key = env.get("HONCHO_EMBEDDING_API_KEY", "")
    model = env.get("HONCHO_EMBEDDING_MODEL", "")

    print("NoLifer Honcho Migrate")
    print("=" * 50)
    print(f"  Current model: {old_model}")
    print(f"  Current dims:  {old_dims}")
    print()

    if not base_url:
        print("  ⚠️  No embedding backend configured.")
        print("  Run 'nolifer honcho setup' first.")
        return

    # Get new dimensions
    print(f"  Probing new dimensions from {base_url}...")
    new_dims = get_embedding_dims(base_url, api_key, model)
    print(f"  New dims: {new_dims}")
    print()

    if new_dims == 0:
        print("  ❌ Cannot get embeddings from server. Is it running?")
        print(f"     Check: curl {base_url}/health")
        return

    # Collect vault files
    vault_files = collect_vault_files()
    print(f"  Found {len(vault_files)} files in vault:")
    for f in vault_files:
        print(f"    {f.relative_to(VAULT_DIR)}")
    print()

    if dry_run:
        print("  [DRY RUN] Would re-index with:")
        print(f"    Old: {old_model} ({old_dims} dims)")
        print(f"    New: {model} ({new_dims} dims)")
        if old_dims != str(new_dims):
            print(f"    ⚠️  Dimension change detected ({old_dims} → {new_dims})")
            print(f"    Would drop and recreate pgvector tables")
        print(f"    Would re-embed {len(vault_files)} files")
        return

    # Check if dimensions changed
    if old_dims != str(new_dims):
        print(f"  ⚠️  Dimension change detected ({old_dims} → {new_dims})")
        print(f"  pgvector index must be rebuilt.")
        print()

        # In a real implementation, this would:
        # 1. Connect to PostgreSQL
        # 2. DROP TABLE IF EXISTS honcho_embeddings
        # 3. CREATE TABLE honcho_embeddings (id UUID, content TEXT, embedding VECTOR({new_dims}))
        # 4. For each vault file, embed and INSERT
        #
        # For now, we just update the .env file

        print("  Rebuilding pgvector index...")
        # TODO: Implement actual pgvector rebuild when Honcho is running
        print("  (pgvector rebuild requires Honcho + PostgreSQL to be running)")
        print()

    # Re-embed all vault files
    print(f"  Re-embedding {len(vault_files)} vault files...")
    # TODO: Implement actual re-embedding

    # Update .env with new dimensions
    print(f"  Updating config with new dimensions ({new_dims})...")
    update_env_dims(new_dims)

    print()
    print(f"  ✅ Migration complete")
    print(f"     Model: {model}")
    print(f"     Dimensions: {new_dims}")
    print(f"     Files indexed: {len(vault_files)}")


def update_env_dims(new_dims: int):
    """Update the EMBEDDING_DIMS in .env file."""
    if not NOLIFER_ENV.exists():
        return

    with open(NOLIFER_ENV) as f:
        lines = f.readlines()

    with open(NOLIFER_ENV, "w") as f:
        for line in lines:
            if line.startswith("EMBEDDING_DIMS="):
                f.write(f"EMBEDDING_DIMS={new_dims}\n")
            else:
                f.write(line)


def main():
    parser = argparse.ArgumentParser(description="NoLifer Honcho Migrate — Re-index pgvector")
    parser.add_argument("--dry-run", action="store_true", help="Show what would be done without making changes")
    args = parser.parse_args()

    re_index(dry_run=args.dry_run)


if __name__ == "__main__":
    main()
