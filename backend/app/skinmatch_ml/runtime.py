"""Pemuatan model ML sekali pakai (singleton) + status kesiapan.

Sebelumnya model dimuat malas di dalam `POST /api/scans`. Akibatnya scan
pertama menanggung seluruh biaya inisialisasi PaddleOCR (menyiapkan unduhan
model, membangun detektor + recognizer) ditambah warm-up inferensi pertama.
Itulah sumber jeda 30-60 detik yang dikeluhkan pengguna.

Modul ini memusatkan pemuatan tersebut agar `main.py` bisa menjalankannya saat
startup, dan request hanya menunggu model yang sudah siap. Endpoint juga bisa
membaca [is_ready] untuk membalas 503 cepat alih-alih membuat klien menunggu
sampai timeout.
"""

from __future__ import annotations

import json
import logging
import sys
import threading
import time
from dataclasses import dataclass
from typing import Any

from app.paths import DATA_DIR, LEXICON_DIR, MODEL_DIR

logger = logging.getLogger(__name__)

# `tiny` dipakai untuk memenuhi target respons scan; `small` ~4x lebih lambat
# di CPU tanpa oneDNN (Windows). Mutu teks label INCI tetap setara pada uji QA.
OCR_TIER = "tiny"


@dataclass(frozen=True)
class MlModels:
    """Kumpulan model yang siap dipakai request."""

    ocr: Any
    matcher: Any
    rules: dict
    calibration: dict


_lock = threading.Lock()
_models: MlModels | None = None
_error: str | None = None
_load_seconds: float | None = None
_warmup_seconds: float | None = None
_thread: threading.Thread | None = None


def is_ready() -> bool:
    """True bila model sudah selesai dimuat dan siap melayani request."""
    return _models is not None


def load_error() -> str | None:
    """Pesan kegagalan pemuatan terakhir, atau None."""
    return _error


def load_seconds() -> float | None:
    """Durasi pemuatan model (detik) pada percobaan yang berhasil."""
    return _load_seconds


def warmup_seconds() -> float | None:
    """Durasi warm-up inferensi pertama (detik)."""
    return _warmup_seconds


def unavailable_message() -> str:
    """Pesan siap tampil ketika model belum bisa dipakai."""
    if _error:
        return "Model analisis gagal dimuat di server."
    return "Model analisis masih disiapkan. Coba lagi beberapa detik lagi."


def get_models() -> MlModels:
    """Ambil model yang sudah dimuat.

    Raises:
        RuntimeError: model belum siap atau pemuatan sebelumnya gagal.
    """
    if _models is not None:
        return _models
    if _error:
        raise RuntimeError(f"model gagal dimuat: {_error}")
    raise RuntimeError("model belum siap")


def load(force: bool = False) -> MlModels:
    """Muat model secara sinkron (memblokir pemanggil).

    Aman dipanggil berulang: pemanggilan kedua hanya mengembalikan instance
    yang sudah ada, kecuali `force=True`.
    """
    global _models, _error, _load_seconds, _warmup_seconds

    with _lock:
        if _models is not None and not force:
            return _models

        _error = None
        started = time.perf_counter()
        try:
            ocr, matcher, rules, calibration = _build_parts()
            _warmup_seconds = _warm_up(ocr)
        except Exception as exc:  # noqa: BLE001 - dicatat lalu diteruskan
            _error = f"{type(exc).__name__}: {exc}"
            logger.exception("gagal memuat model ML")
            raise

        _models = MlModels(
            ocr=ocr, matcher=matcher, rules=rules, calibration=calibration
        )
        _load_seconds = round(time.perf_counter() - started, 2)
        logger.info(
            "model ML siap dalam %.2f detik (warm-up %.2f detik)",
            _load_seconds,
            _warmup_seconds or 0.0,
        )
        return _models


def start_loading() -> None:
    """Mulai pemuatan di thread latar agar server tetap bisa menerima request.

    `/health` akan melaporkan `model_ready: false` sampai pemuatan selesai.
    """
    global _thread

    with _lock:
        if _models is not None:
            return
        if _thread is not None and _thread.is_alive():
            return
        _thread = threading.Thread(
            target=_load_quietly,
            name="ml-preload",
            daemon=True,
        )
        _thread.start()


def _load_quietly() -> None:
    try:
        load()
    except Exception:  # noqa: BLE001 - sudah dicatat di `load`
        pass


def _build_parts() -> tuple[Any, Any, dict, dict]:
    # Impor berat dilakukan di sini supaya `app.main` tetap ringan saat impor.
    from app.skinmatch_ml.ocr.engine import create_ocr
    from app.skinmatch_ml.text.fuzzy import FuzzyLexiconMatcher
    from app.skinmatch_ml.assess.evidence import load_rules

    ocr = create_ocr(tier=OCR_TIER)
    matcher = FuzzyLexiconMatcher.from_files(
        LEXICON_DIR / "lexicon_v1.csv",
        LEXICON_DIR / "alias_v1.csv",
    )
    rules = load_rules(DATA_DIR / "ingredient_rules.json")
    calibration = json.loads(
        (DATA_DIR / "calibration.json").read_text(encoding="utf-8")
    )
    return ocr, matcher, rules, calibration


def _warm_up(ocr: Any) -> float | None:
    """Jalankan inferensi pertama pada gambar sintetis.

    Inferensi pertama Paddle biasanya jauh lebih lambat karena alokasi buffer
    dan kompilasi kernel. Mengeluarkannya dari request membuat scan pertama
    pengguna tidak lagi menanggung biaya itu. Kegagalan di sini diabaikan:
    model tetap dianggap siap.
    """
    try:
        import cv2
        import numpy as np
    except Exception:  # noqa: BLE001
        logger.warning("warm-up dilewati: numpy/cv2 tidak tersedia")
        return None

    image = np.full((480, 640, 3), 255, dtype=np.uint8)
    cv2.putText(
        image,
        "INGREDIENTS AQUA GLYCERIN",
        (20, 250),
        cv2.FONT_HERSHEY_SIMPLEX,
        0.9,
        (0, 0, 0),
        2,
        cv2.LINE_AA,
    )

    started = time.perf_counter()
    try:
        ocr.predict(image)
    except Exception:  # noqa: BLE001
        logger.warning("warm-up OCR gagal (diabaikan)", exc_info=True)
        return None

    elapsed = round(time.perf_counter() - started, 2)
    logger.info("warm-up OCR %.2f detik", elapsed)
    return elapsed
