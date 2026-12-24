"""Utilitas bersama skrip gold standard."""

from __future__ import annotations

import json
from pathlib import Path

CONDITIONS: tuple[str, ...] = (
    "jelas",
    "redup",
    "miring",
    "melengkung",
    "glare",
)

# Catatan: kondisi `huruf_kecil` (komposisi 4-6 pt) dibatalkan karena tidak ada
# satu pun foto yang memenuhinya. Ini dicatat sebagai keterbatasan di
# SPEC-ML §12.4, bukan sebagai hasil.


def load_inventory(gold_dir: Path) -> dict:
    path = gold_dir / "inventory.json"
    if not path.exists():
        raise FileNotFoundError(
            f"inventory.json tidak ada: {path}\n"
            "Jalankan dulu: .venv\\Scripts\\python.exe scripts\\prepare_gold.py --apply"
        )
    return json.loads(path.read_text(encoding="utf-8"))


REPORT_CANDIDATES: tuple[str, ...] = (
    "ocr_small.json",
    "ocr_full.json",
    "ocr_tiny.json",
)


def default_report(gold_dir: Path) -> Path:
    """Laporan OCR terbaru yang tersedia.

    Urutan preferensi mengikuti tier yang dipakai untuk evaluasi akhir:
    `small` (terukur 12,5 s/foto) lebih dulu, lalu `medium` (lengkap tetapi
    lambat), lalu `tiny`.
    """
    for name in REPORT_CANDIDATES:
        candidate = gold_dir / "reports" / name
        if candidate.exists():
            return candidate
    raise FileNotFoundError(
        f"Tidak ada laporan OCR di {gold_dir / 'reports'}\n"
        "Jalankan dulu: .venv\\Scripts\\python.exe scripts\\run_gold_ocr.py"
    )


def pick_source(photos: list[dict]) -> dict:
    """Foto terbaik sebagai sumber transkripsi.

    Utamakan `jelas`. Bila tidak ada, pilih skor tertinggi dari ketajaman,
    kecerahan yang wajar, dan pantulan yang rendah.
    """
    jelas = [p for p in photos if p.get("condition") == "jelas"]
    pool = jelas or photos

    def skor(photo: dict) -> float:
        metrics = photo.get("metrics") or {}
        blur = float(metrics.get("blur") or 0.0)
        bright = float(metrics.get("brightness") or 0.0)
        glare = float(metrics.get("glare_pct") or 0.0)
        return blur - glare * 20.0 - abs(bright - 150.0) * 0.5

    return max(pool, key=skor)
