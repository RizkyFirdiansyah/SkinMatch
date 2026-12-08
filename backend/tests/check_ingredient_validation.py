"""Cek mandiri validasi daftar bahan INCI (tanpa pytest).

Tidak butuh server maupun database: hanya lexicon dan fungsi validasi.

Jalankan dari `backend/`:
    .venv/Scripts/python.exe tests/check_ingredient_validation.py
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.skinmatch_ml.text.extract import LexiconMatcher
from app.skinmatch_ml.text.validate import check_ingredient_list

BACKEND_DIR = Path(__file__).resolve().parents[1]

# (nama kasus, teks OCR, keyakinan OCR, reason yang diharapkan, minimal bahan)
CASES = [
    ("teks kosong", "", 95.0, "unreadable", 0),
    ("teks hanya spasi", "   \n\t ", 95.0, "unreadable", 0),
    (
        "teks bahan tetapi OCR tidak yakin",
        "Aqua, Glycerin, Niacinamide",
        10.0,
        "unreadable",
        0,
    ),
    (
        "teks pemasaran tanpa bahan",
        "Melembapkan kulit kering dan menjaga skin barrier tetap sehat.",
        95.0,
        "no_ingredients",
        0,
    ),
    ("hanya satu bahan", "Aqua", 95.0, "no_ingredients", 1),
    (
        "tiga bahan tanpa penanda",
        "Aqua, Glycerin, Niacinamide",
        95.0,
        None,
        3,
    ),
    (
        "label lengkap dengan penanda",
        "INGREDIENTS: Aqua, Glycerin, Niacinamide, Panthenol, Tocopherol",
        95.0,
        None,
        3,
    ),
    (
        "kata bahan dipakai teks pemasaran",
        "Bahan alami pilihan untuk kulit cerah dan lembut sepanjang hari",
        95.0,
        "not_inci",
        0,
    ),
    (
        "penanda ada tetapi isi bukan nama bahan",
        "KOMPOSISI: produk ini dibuat dari bahan terbaik untuk Anda",
        95.0,
        "not_inci",
        0,
    ),
    (
        "kandungan pemasaran sebelum daftar bahan",
        "Diperkaya kandungan ekstrak Japanese Mugwort untuk melindungi kulit. "
        "Ingredients: Aqua, Glycerin, Niacinamide, Panthenol",
        95.0,
        None,
        4,
    ),
    (
        "penanda salah baca OCR",
        "Ingredlents: Aqua, Glycerin, Niacinamide",
        95.0,
        None,
        3,
    ),
]


def main() -> int:
    matcher = LexiconMatcher.from_files(
        BACKEND_DIR / "data/lexicon/lexicon_v1.csv",
        BACKEND_DIR / "data/lexicon/alias_v1.csv",
    )

    failures = 0
    for name, text, confidence, expected_reason, expected_min in CASES:
        result = check_ingredient_list(text, matcher, confidence)
        expected_ok = expected_reason is None

        problems: list[str] = []
        if result.ok != expected_ok:
            problems.append(f"ok={result.ok}, seharusnya {expected_ok}")
        if result.reason != expected_reason:
            problems.append(f"reason={result.reason!r}, seharusnya {expected_reason!r}")
        if result.ingredients < expected_min:
            problems.append(
                f"bahan={result.ingredients}, minimal {expected_min}"
            )
        if not expected_ok and not result.message:
            problems.append("pesan penolakan kosong")
        if expected_ok and result.message is not None:
            problems.append("hasil lolos tidak boleh membawa pesan penolakan")

        status = "OK  " if not problems else "GAGAL"
        detail = (
            f"reason={result.reason!r} bahan={result.ingredients} "
            f"cakupan={result.coverage:.2f}"
        )
        print(f"[{status}] {name}: {detail}")
        for problem in problems:
            print(f"        - {problem}")

        if problems:
            failures += 1

    print()
    if failures:
        print(f"{failures} kasus gagal dari {len(CASES)}.")
        return 1

    print(f"Semua {len(CASES)} kasus lolos.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
