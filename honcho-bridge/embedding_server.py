#!/usr/bin/env python3
"""
NoLifer Local Embedding Server
==============================
A minimal FastAPI server that wraps sentence-transformers models
and exposes an OpenAI-compatible /v1/embeddings endpoint.

Usage:
    python embedding_server.py --model nomic-ai/nomic-embed-text-v1.5 --port 8082
    python embedding_server.py --model BAAI/bge-small-en-v1.5 --port 8082

The server loads the model once on startup and keeps it in memory.
All requests are served from the in-memory model.
"""

import argparse
import logging
import sys
import time
from typing import List, Optional

try:
    from fastapi import FastAPI
    from fastapi.responses import JSONResponse
    from pydantic import BaseModel
    import uvicorn
except ImportError:
    print("ERROR: FastAPI not installed. Run: pip install fastapi uvicorn pydantic", file=sys.stderr)
    sys.exit(1)

try:
    from sentence_transformers import SentenceTransformer
except ImportError:
    print("ERROR: sentence-transformers not installed. Run: pip install sentence-transformers", file=sys.stderr)
    sys.exit(1)

# ─── Logging ──────────────────────────────────────────────────────────────────
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger("nolifer-embeddings")

# ─── Models ───────────────────────────────────────────────────────────────────

class EmbeddingRequest(BaseModel):
    input: str | List[str]
    model: Optional[str] = None
    encoding_format: Optional[str] = "float"
    dimensions: Optional[int] = None


class EmbeddingData(BaseModel):
    embedding: List[float]
    index: int
    object: str = "embedding"


class EmbeddingResponse(BaseModel):
    model: str
    data: List[EmbeddingData]
    object: str = "list"
    usage: dict


# ─── App ──────────────────────────────────────────────────────────────────────

app = FastAPI(title="NoLifer Embedding Server", version="1.0.0")
model: Optional[SentenceTransformer] = None
model_name: str = ""
model_dims: int = 0


@app.on_event("startup")
async def load_model():
    global model, model_name, model_dims
    logger.info(f"Loading model: {model_name}")
    start = time.time()
    model = SentenceTransformer(model_name)
    model_dims = model.get_sentence_embedding_dimension()
    elapsed = time.time() - start
    logger.info(f"Model loaded: {model_name} ({model_dims} dims) in {elapsed:.1f}s")


@app.get("/health")
async def health():
    """Health check endpoint."""
    if model is None:
        return JSONResponse(
            status_code=503,
            content={"status": "loading", "model": model_name},
        )
    return {
        "status": "ok",
        "model": model_name,
        "dimensions": model_dims,
    }


@app.get("/v1/models")
async def list_models():
    """List available models (OpenAI-compatible)."""
    return {
        "object": "list",
        "data": [
            {
                "id": model_name,
                "object": "model",
                "owned_by": "nolifer",
            }
        ],
    }


@app.post("/v1/embeddings")
async def create_embeddings(request: EmbeddingRequest):
    """Create embeddings for the input text (OpenAI-compatible)."""
    if model is None:
        return JSONResponse(
            status_code=503,
            content={"error": {"message": "Model not loaded yet", "type": "model_loading"}},
        )

    # Normalize input to list
    if isinstance(request.input, str):
        texts = [request.input]
    else:
        texts = request.input

    # Generate embeddings
    start = time.time()
    embeddings = model.encode(texts, convert_to_numpy=True)
    elapsed = time.time() - start

    # Build response
    data = [
        EmbeddingData(
            embedding=emb.tolist(),
            index=i,
            object="embedding",
        )
        for i, emb in enumerate(embeddings)
    ]

    # Estimate token count (rough: 1 token ≈ 4 chars)
    total_chars = sum(len(t) for t in texts)
    token_estimate = total_chars // 4

    return EmbeddingResponse(
        model=model_name,
        data=data,
        object="list",
        usage={
            "prompt_tokens": token_estimate,
            "total_tokens": token_estimate,
        },
    )


# ─── Main ─────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(description="NoLifer Local Embedding Server")
    parser.add_argument(
        "--model",
        default="nomic-ai/nomic-embed-text-v1.5",
        help="Sentence-transformers model name (default: nomic-ai/nomic-embed-text-v1.5)",
    )
    parser.add_argument(
        "--host",
        default="127.0.0.1",
        help="Host to bind (default: 127.0.0.1)",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=8082,
        help="Port to bind (default: 8082)",
    )
    parser.add_argument(
        "--log-level",
        default="info",
        choices=["debug", "info", "warning", "error"],
        help="Log level (default: info)",
    )
    args = parser.parse_args()

    global model_name
    model_name = args.model

    logger.info("=" * 60)
    logger.info("NoLifer Embedding Server")
    logger.info(f"  Model: {args.model}")
    logger.info(f"  Host:  {args.host}:{args.port}")
    logger.info("=" * 60)

    uvicorn.run(
        app,
        host=args.host,
        port=args.port,
        log_level=args.log_level,
    )


if __name__ == "__main__":
    main()
