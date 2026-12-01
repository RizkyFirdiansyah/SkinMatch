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

# `small` adalah default terukur: `medium` 16x lebih lambat dengan mutu teks
# setara pada foto label asli (SPEC-ML 12.5). `tiny` belum dinilai pada anotasi.
OCR_TIER = "small"


@dataclass(frozen=True)
class MlModels:
    """Kumpulan model yang siap dipakai request."""

    ocr: Any
    matcher: Any
    clf: Any
    labels: dict
    rules: dict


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
            ocr, matcher, clf, labels, rules = _build_parts()
            _warmup_seconds = _warm_up(ocr)
        except Exception as exc:  # noqa: BLE001 - dicatat lalu diteruskan
            _error = f"{type(exc).__name__}: {exc}"
            logger.exception("gagal memuat model ML")
            raise

        _models = MlModels(
            ocr=ocr, matcher=matcher, clf=clf, labels=labels, rules=rules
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


def _build_parts() -> tuple[Any, Any, Any, dict, dict]:
    # Impor berat dilakukan di sini supaya `app.main` tetap ringan saat impor.
    from app.skinmatch_ml.ocr.engine import create_ocr
    from app.skinmatch_ml.text.extract import LexiconMatcher
    from app.skinmatch_ml.text.ingredient_safety import load_rules

    ocr = create_ocr(tier=OCR_TIER)
    matcher = LexiconMatcher.from_files(
        LEXICON_DIR / "lexicon_v1.csv",
        LEXICON_DIR / "alias_v1.csv",
    )

    # joblib menyimpan referensi modul `skinmatch_ml.*` (bukan `app.skinmatch_ml`),
    # jadi alias ini wajib dipasang sebelum unpickle.
    _register_joblib_modules()

    import joblib

    clf = joblib.load(MODEL_DIR / "model.joblib")
    labels = json.loads((MODEL_DIR / "labels.json").read_text(encoding="utf-8"))
    rules = load_rules(DATA_DIR / "ingredient_rules.json")
    return ocr, matcher, clf, labels, rules


def _register_joblib_modules() -> None:
    import app.skinmatch_ml
    import app.skinmatch_ml.classify
    import app.skinmatch_ml.classify.model
    import app.skinmatch_ml.ocr
    import app.skinmatch_ml.text

    sys.modules["skinmatch_ml"] = app.skinmatch_ml
    sys.modules["skinmatch_ml.classify"] = app.skinmatch_ml.classify
    sys.modules["skinmatch_ml.classify.model"] = app.skinmatch_ml.classify.model
    sys.modules["skinmatch_ml.text"] = app.skinmatch_ml.text
    sys.modules["skinmatch_ml.ocr"] = app.skinmatch_ml.ocr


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
