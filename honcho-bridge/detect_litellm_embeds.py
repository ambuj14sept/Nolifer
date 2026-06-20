#!/usr/bin/env python3
"""
NoLifer LiteLLM Embedding Detector
===================================
Probes a LiteLLM proxy for available embedding models.
Tests each known model and categorizes results.

Usage:
    python detect_litellm_embeds.py --base-url https://grid.ai.juspay.net/v1 --api-key $OPENCODE_AUTH_TOKEN
    python detect_litellm_embeds.py --base-url https://grid.ai.juspay.net/v1 --api-key $OPENCODE_AUTH_TOKEN --json
"""

import argparse
import json
import os
import sys
import time
from typing import Optional

try:
    import requests
except ImportError:
    print("ERROR: requests not installed. Run: pip install requests", file=sys.stderr)
    sys.exit(1)


# ─── Known Embedding Models ───────────────────────────────────────────────────

EMBEDDING_MODELS = [
    {
        "name": "embed-marqo-ecommerce-b",
        "backend": "openai/Marqo/marqo-ecommerce-embeddings-B",
        "quality": "⚠️  e-commerce domain (poor for code review)",
        "domain": "e-commerce",
        "expected_dims": 512,
    },
    {
        "name": "gemini-embedding-001",
        "backend": "gemini-embedding-001",
        "quality": "✅ general-purpose (good for code review)",
        "domain": "general",
        "expected_dims": 768,
    },
    {
        "name": "text-embedding-005",
        "backend": "text-embedding-005",
        "quality": "✅ general-purpose (good for code review)",
        "domain": "general",
        "expected_dims": 768,
    },
    {
        "name": "nomic-embed-text-v1.5",
        "backend": "nomic-ai/nomic-embed-text-v1.5",
        "quality": "✅ general-purpose (good for code review)",
        "domain": "general",
        "expected_dims": 768,
    },
    {
        "name": "bge-small-en-v1.5",
        "backend": "BAAI/bge-small-en-v1.5",
        "quality": "✅ general-purpose (good for code review)",
        "domain": "general",
        "expected_dims": 384,
    },
]

TEST_INPUT = "SQL injection vulnerability in query construction — unwrap panics at runtime"


# ─── Detection ────────────────────────────────────────────────────────────────

def probe_model(base_url: str, api_key: str, model_name: str) -> dict:
    """Test a single embedding model on the proxy."""
    url = f"{base_url}/embeddings"
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }
    payload = {
        "input": TEST_INPUT,
        "model": model_name,
    }

    try:
        start = time.time()
        resp = requests.post(url, headers=headers, json=payload, timeout=15)
        elapsed = time.time() - start

        if resp.status_code == 200:
            data = resp.json()
            if "data" in data and len(data["data"]) > 0:
                dims = len(data["data"][0]["embedding"])
                return {
                    "status": "works",
                    "dims": dims,
                    "latency_ms": round(elapsed * 1000),
                }
            else:
                return {"status": "error", "message": "No embedding in response"}

        error_data = resp.json()
        error_msg = error_data.get("error", {}).get("message", str(resp.status_code))
        error_type = error_data.get("error", {}).get("type", "")

        if "budget_exceeded" in error_type or "spend" in error_msg.lower():
            return {"status": "spend_limit", "message": error_msg}
        elif "team_model_access_denied" in error_type or "not allowed" in error_msg.lower():
            return {"status": "no_access", "message": error_msg}
        elif resp.status_code == 404:
            return {"status": "not_found", "message": "Model not found on proxy"}
        else:
            return {"status": "error", "message": error_msg}

    except requests.exceptions.Timeout:
        return {"status": "timeout", "message": "Request timed out (15s)"}
    except requests.exceptions.ConnectionError:
        return {"status": "connection_error", "message": "Cannot connect to proxy"}
    except Exception as e:
        return {"status": "error", "message": str(e)}


def detect_all(base_url: str, api_key: str) -> list:
    """Probe all known embedding models on the proxy."""
    results = []
    for model in EMBEDDING_MODELS:
        print(f"  Testing {model['name']}...", end=" ", flush=True)
        result = probe_model(base_url, api_key, model["name"])
        result["name"] = model["name"]
        result["backend"] = model["backend"]
        result["quality"] = model["quality"]
        result["domain"] = model["domain"]
        result["expected_dims"] = model["expected_dims"]

        if result["status"] == "works":
            print(f"✅ works ({result['dims']} dims, {result['latency_ms']}ms)")
        elif result["status"] == "spend_limit":
            print(f"❌ spend limit")
        elif result["status"] == "no_access":
            print(f"❌ no access")
        elif result["status"] == "not_found":
            print(f"❌ not found")
        else:
            print(f"❌ error")

        results.append(result)
    return results


# ─── Display ──────────────────────────────────────────────────────────────────

def display_results(results: list):
    """Pretty-print detection results."""
    print()
    print("┌" + "─" * 78 + "┐")
    print("│" + " NoLifer — LiteLLM Embedding Detection Results".ljust(78) + "│")
    print("└" + "─" * 78 + "┘")
    print()

    working = [r for r in results if r["status"] == "works"]
    blocked = [r for r in results if r["status"] in ("spend_limit", "no_access")]
    not_found = [r for r in results if r["status"] == "not_found"]
    errors = [r for r in results if r["status"] not in ("works", "spend_limit", "no_access", "not_found")]

    if working:
        print("  ✅ Working Models:")
        for r in working:
            print(f"     {r['name']:<30} {r['dims']} dims  {r['latency_ms']}ms  {r['quality']}")
        print()

    if blocked:
        print("  ❌ Blocked Models:")
        for r in blocked:
            status_label = "spend limit" if r["status"] == "spend_limit" else "no access"
            print(f"     {r['name']:<30} {status_label:<15} {r['quality']}")
        print()

    if not_found:
        print("  ❓ Not Found (ask team to host):")
        for r in not_found:
            print(f"     {r['name']:<30} {r['quality']}")
        print()

    if errors:
        print("  ⚠️  Errors:")
        for r in errors:
            print(f"     {r['name']:<30} {r['status']}: {r.get('message', '')[:50]}")
        print()

    if working:
        best = working[0]
        print(f"  → Recommended: {best['name']} ({best['dims']} dims)")
        if best["domain"] == "e-commerce":
            print(f"  ⚠️  Warning: {best['name']} is an e-commerce domain model.")
            print(f"     Semantic quality for code review content will be suboptimal.")
            print(f"     Consider hosting nomic-embed-text-v1.5 on your infra for better results.")
            print(f"     See: https://huggingface.co/nomic-ai/nomic-embed-text-v1.5")
            print()
    else:
        print("  ⚠️  No working embedding models found on the proxy.")
        print("     Options:")
        print("     1. Ask your team to host nomic-embed-text-v1.5 on the proxy")
        print("     2. Ask your team to increase spend limit for gemini-embedding-001")
        print("     3. Use local embedding mode instead (nolifer honcho setup → local)")

    print()


# ─── Main ─────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(description="NoLifer LiteLLM Embedding Detector")
    parser.add_argument(
        "--base-url",
        default=os.environ.get("LITELLM_BASE_URL", "https://grid.ai.juspay.net/v1"),
        help="LiteLLM proxy base URL (default: from LITELLM_BASE_URL env or https://grid.ai.juspay.net/v1)",
    )
    parser.add_argument(
        "--api-key",
        default=os.environ.get("LITELLM_API_KEY", os.environ.get("OPENCODE_AUTH_TOKEN", "")),
        help="API key for the proxy (default: from LITELLM_API_KEY or OPENCODE_AUTH_TOKEN env)",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Output results as JSON (for scripting)",
    )
    args = parser.parse_args()

    if not args.api_key:
        print("ERROR: No API key provided. Set OPENCODE_AUTH_TOKEN or pass --api-key", file=sys.stderr)
        sys.exit(1)

    if not args.json:
        print(f"Detecting embedding models on: {args.base_url}")
        print(f"Using API key: {args.api_key[:8]}...")
        print()

    results = detect_all(args.base_url, args.api_key)

    if args.json:
        print(json.dumps(results, indent=2))
    else:
        display_results(results)


if __name__ == "__main__":
    main()
