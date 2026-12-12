from __future__ import annotations

import argparse
from contextlib import asynccontextmanager
import gc
import os
from pathlib import Path
import re
import sys
import time
from typing import Any

from fastapi import FastAPI, HTTPException
from huggingface_hub import snapshot_download
from pydantic import BaseModel, Field
import torch
import uvicorn

RESERVED_TOKEN_RE = re.compile(r"<\|[^|>]{1,64}\|>")


def env_bool(name: str, default: bool) -> bool:
    raw = os.getenv(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


def load_hf_token() -> str | None:
    for candidate in (
        os.getenv("HF_TOKEN_FILE"),
        (
            str(Path(cred_dir) / "hf-token")
            if (cred_dir := os.getenv("CREDENTIALS_DIRECTORY"))
            else None
        ),
    ):
        if candidate and Path(candidate).is_file():
            token = Path(candidate).read_text(encoding="utf-8").strip()
            return token or None
    return os.getenv("HF_TOKEN") or None


MODEL_ID = os.getenv("MODEL_ID", "perplexity-ai/pplx-decider-flash-v1.3")
MODEL_REVISION = os.getenv("MODEL_REVISION") or None
USE_FAST = env_bool("USE_FAST", True)
USE_FP8 = env_bool("USE_FP8", True)
FAST_COMPILE_RAW = os.getenv("FAST_COMPILE", "none").strip().lower()
FAST_COMPILE = (
    None
    if FAST_COMPILE_RAW in {"", "none", "false", "0"}
    else FAST_COMPILE_RAW
)
CUDA_GRAPHS = env_bool("CUDA_GRAPHS", False)
DECIDER_MODE = os.getenv("DECIDER_MODE", "isolated")
TOKEN_BUDGET = int(os.getenv("TOKEN_BUDGET", "16384"))
MAX_LENGTH = int(os.getenv("MAX_LENGTH", "32768"))
ENABLE_LOCATE = env_bool("ENABLE_LOCATE", False)
STRIP_RESERVED_TOKENS = env_bool("STRIP_RESERVED_TOKENS", True)

state_store: dict[str, Any] = {
    "decider": None,
    "ready": False,
    "load_seconds": None,
}


def sanitize_state(raw_state: Any) -> tuple[Any, bool]:
    if not STRIP_RESERVED_TOKENS:
        return raw_state, False
    if isinstance(raw_state, str):
        found = bool(RESERVED_TOKEN_RE.search(raw_state))
        cleaned = RESERVED_TOKEN_RE.sub("[RESERVED_TOKEN_STRIPPED]", raw_state)
        return cleaned, found
    if isinstance(raw_state, dict):
        any_found = False
        cleaned_dict: dict[Any, Any] = {}
        for key, value in raw_state.items():
            cleaned_val, found = sanitize_state(value)
            any_found = any_found or found
            cleaned_dict[key] = cleaned_val
        return cleaned_dict, any_found
    if isinstance(raw_state, list):
        any_found = False
        cleaned_list = []
        for item in raw_state:
            cleaned_item, found = sanitize_state(item)
            any_found = any_found or found
            cleaned_list.append(cleaned_item)
        return cleaned_list, any_found
    return raw_state, False


def resolve_checkpoint() -> Path:
    local_dir = Path(MODEL_ID)
    if local_dir.is_dir():
        print(f"[startup] Using local checkpoint {local_dir}", flush=True)
        return local_dir
    print(
        f"[startup] Resolving {MODEL_ID} (revision={MODEL_REVISION})",
        flush=True,
    )
    return Path(
        snapshot_download(
            MODEL_ID,
            revision=MODEL_REVISION,
            token=load_hf_token(),
        )
    )


@asynccontextmanager
async def lifespan(_app: FastAPI):
    t0 = time.perf_counter()
    checkpoint = resolve_checkpoint()

    src_path = checkpoint / "source" / "src"
    if src_path.is_dir() and str(src_path) not in sys.path:
        sys.path.insert(0, str(src_path))

    from pplx_decider import Decider, FastOptions
    from pplx_decider import fast as pplx_fast
    from pplx_decider import model as pplx_model

    device = "cuda" if torch.cuda.is_available() else "cpu"
    fast_arg: bool | FastOptions = False
    if USE_FAST and device == "cuda":
        fast_arg = FastOptions(
            compile=FAST_COMPILE,  # type: ignore[arg-type]
            cuda_graphs=CUDA_GRAPHS,
            token_budget=TOKEN_BUDGET,
            prune_last=True,
            fp8=USE_FP8,
            prefetch=True,
        )

    locate_arg = ENABLE_LOCATE if not fast_arg else False
    print(
        f"[startup] Loading Decider on {device}: fast={bool(fast_arg)}, "
        f"fp8={USE_FP8}, compile={FAST_COMPILE}, cuda_graphs={CUDA_GRAPHS}, "
        f"mode={DECIDER_MODE}, locate={locate_arg}",
        flush=True,
    )

    # Quantize decoder linears to FP8 on CPU to avoid a BF16 VRAM spike
    orig_backbone = pplx_model._backbone
    if fast_arg and USE_FP8 and device == "cuda":
        def _cpu_fp8_backbone(
            ckpt: Path,
            cfg: dict[str, Any],
            dtype: torch.dtype,
        ):
            backbone = orig_backbone(ckpt, cfg, dtype)
            pplx_fast.to_fp8(backbone.language_model.layers)
            gc.collect()
            return backbone

        pplx_model._backbone = _cpu_fp8_backbone

    try:
        decider = Decider.from_pretrained(
            checkpoint,
            device=device,
            fast=fast_arg,
            mode=DECIDER_MODE,
            max_length=MAX_LENGTH,
            locate=locate_arg,
        )
    finally:
        pplx_model._backbone = orig_backbone

    if device == "cuda":
        gc.collect()
        torch.cuda.empty_cache()
        alloc_mb = torch.cuda.memory_allocated() / (1024**2)
        resv_mb = torch.cuda.memory_reserved() / (1024**2)
        elapsed = time.perf_counter() - t0
        gpu_name = torch.cuda.get_device_name(0)
        print(
            f"[startup] Ready in {elapsed:.1f}s | GPU={gpu_name} | "
            f"VRAM allocated={alloc_mb:.1f} MiB, reserved={resv_mb:.1f} MiB",
            flush=True,
        )

    state_store["decider"] = decider
    state_store["ready"] = True
    state_store["load_seconds"] = round(time.perf_counter() - t0, 2)
    try:
        yield
    finally:
        state_store["decider"] = None
        state_store["ready"] = False
        gc.collect()
        if torch.cuda.is_available():
            torch.cuda.empty_cache()


app = FastAPI(title=f"Decision Server ({MODEL_ID})", lifespan=lifespan)


class DecisionRequest(BaseModel):
    state: Any
    questions: dict[str, dict[str, Any]]
    images: list[str] | None = None
    temperature: float | None = None
    model: str | None = None
    sanitize: bool | None = None


class BatchDecisionRequest(BaseModel):
    requests: list[DecisionRequest] = Field(..., min_length=1)
    temperature: float | None = None


def _require_decider() -> Any:
    decider = state_store["decider"]
    if decider is None:
        raise HTTPException(status_code=503, detail="Model not ready")
    return decider


def _build_payload(req: DecisionRequest) -> tuple[dict[str, Any], bool]:
    do_sanitize = (
        STRIP_RESERVED_TOKENS if req.sanitize is None else req.sanitize
    )
    cleaned_state, stripped = (
        sanitize_state(req.state) if do_sanitize else (req.state, False)
    )
    payload: dict[str, Any] = {
        "state": cleaned_state,
        "questions": req.questions,
    }
    if req.images:
        payload["images"] = req.images
    return payload, stripped


@app.get("/health")
def health() -> dict[str, Any]:
    if not state_store["ready"]:
        raise HTTPException(status_code=503, detail="Model still loading")
    gpu_info: dict[str, Any] = {"cuda_available": torch.cuda.is_available()}
    if torch.cuda.is_available():
        gpu_info.update(
            {
                "gpu_name": torch.cuda.get_device_name(0),
                "vram_allocated_mb": round(
                    torch.cuda.memory_allocated() / (1024**2),
                    1,
                ),
                "vram_reserved_mb": round(
                    torch.cuda.memory_reserved() / (1024**2),
                    1,
                ),
            }
        )
    return {
        "status": "ok",
        "model": MODEL_ID,
        "fast": USE_FAST,
        "fp8": USE_FP8 and USE_FAST,
        "compile": FAST_COMPILE,
        "cuda_graphs": CUDA_GRAPHS,
        "mode": DECIDER_MODE,
        "locate": ENABLE_LOCATE and not USE_FAST,
        "load_seconds": state_store["load_seconds"],
        **gpu_info,
    }


@app.post("/v1/decisions")
@app.post("/api/alpha/decisions")
@app.post("/v1/systemone")
def decide(req: DecisionRequest) -> dict[str, Any]:
    decider = _require_decider()
    payload, stripped = _build_payload(req)
    t0 = time.perf_counter()
    try:
        resp = decider.decide(payload, temperature=req.temperature)
    except Exception as exc:
        detail = f"{type(exc).__name__}: {exc}"
        raise HTTPException(status_code=422, detail=detail) from exc
    return {
        "model": MODEL_ID,
        "provider": "local-zdr",
        "answers": resp["answers"],
        "usage": resp.get("usage", {}),
        "latency_ms": round((time.perf_counter() - t0) * 1000.0, 2),
        "reserved_tokens_stripped": stripped,
    }


@app.post("/v1/decisions/batch")
def decide_batch(req: BatchDecisionRequest) -> dict[str, Any]:
    decider = _require_decider()
    pairs = [_build_payload(item) for item in req.requests]
    payloads = [payload for payload, _ in pairs]
    stripped_flags = [stripped for _, stripped in pairs]
    t0 = time.perf_counter()
    try:
        resps = decider.decide(payloads, temperature=req.temperature)
    except Exception as exc:
        detail = f"{type(exc).__name__}: {exc}"
        raise HTTPException(status_code=422, detail=detail) from exc
    return {
        "model": MODEL_ID,
        "provider": "local-zdr",
        "results": [
            {
                "answers": resp["answers"],
                "usage": resp.get("usage", {}),
                "reserved_tokens_stripped": stripped,
            }
            for resp, stripped in zip(resps, stripped_flags, strict=True)
        ],
        "batch_latency_ms": round((time.perf_counter() - t0) * 1000.0, 2),
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Perplexity Decider local FastAPI server",
    )
    parser.add_argument(
        "--host",
        default=os.getenv("HOST", "127.0.0.1"),
        help="Host address to bind",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=int(os.getenv("PORT", "8001")),
        help="TCP port to listen on",
    )
    args = parser.parse_args()
    uvicorn.run(app, host=args.host, port=args.port, workers=1)


if __name__ == "__main__":
    main()
