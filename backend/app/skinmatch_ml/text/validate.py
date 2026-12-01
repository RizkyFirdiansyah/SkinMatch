"""Validasi bahwa teks OCR benar-benar memuat daftar bahan INCI.

Dipakai serving sebelum klasifikasi dijalankan. Tanpa validasi ini, gambar
yang bukan label komposisi tetap menghasilkan verdict "cocok"/"tidak_cocok"
dari model yang diberi masukan kosong — hasil yang menyesatkan pengguna.

Tiga kegagalan yang dibedakan:

1. `unreadable`      — teks tidak terbaca (kosong / keyakinan OCR rendah).
2. `no_ingredients`  — tidak ada penanda komposisi dan bahan yang dikenali
                       kurang dari `MIN_INGREDIENTS`.
3. `not_inci`        — ada penanda komposisi, tetapi isi bloknya tidak cocok
                       dengan lexicon bahan (mis. teks pemasaran).

Ambang sengaja konservatif: menolak gambar yang jelas bukan daftar bahan,
tetapi tidak menghukum label pendek yang hanya memuat 3 bahan.
"""

from __future__ import annotations

from dataclasses import dataclass

from app.skinmatch_ml.ocr.section import extract_ingredients_block
from app.skinmatch_ml.text.extract import LexiconMatcher, normalize_for_match

# Jumlah minimal bahan yang harus dikenali agar sebuah gambar dianggap label
# komposisi, kecuali penanda "ingredients/komposisi/bahan" ditemukan.
MIN_INGREDIENTS = 3

# Rata-rata rec_score PaddleOCR (0-100). Di bawah ini teks dianggap tidak
# terbaca; nilai normal pada label asli 90-99.
MIN_OCR_CONFIDENCE = 30.0

# Porsi karakter ternormalisasi yang cocok dengan lexicon. Saat penanda
# komposisi ditemukan, sebagian teks sah (angka, merek, keterangan kurung)
# memang tidak ada di lexicon, jadi ambangnya lebih longgar. Tanpa penanda,
# teks harus didominasi nama bahan agar tidak salah menerima teks pemasaran.
MIN_COVERAGE_WITH_MARKER = 0.20
MIN_COVERAGE_WITHOUT_MARKER = 0.45

MESSAGE_UNREADABLE = (
    "Teks pada gambar tidak terbaca. Pastikan pencahayaan cukup dan kamera fokus."
)
MESSAGE_NO_INGREDIENTS = (
    "Daftar bahan INCI tidak ditemukan pada gambar. Pastikan foto menampilkan "
    "bagian komposisi produk."
)
MESSAGE_NOT_INCI = (
    "Teks pada gambar tidak sesuai dengan daftar bahan INCI. Pindai ulang "
    "pada bagian komposisi produk."
)

REASON_MESSAGES = {
    "unreadable": MESSAGE_UNREADABLE,
    "no_ingredients": MESSAGE_NO_INGREDIENTS,
    "not_inci": MESSAGE_NOT_INCI,
}


@dataclass(frozen=True)
class IngredientCheck:
    """Hasil validasi daftar bahan."""

    ok: bool
    reason: str | None
    message: str | None
    ingredients: int
    coverage: float
    has_marker: bool

    def as_details(self) -> dict:
        """Bentuk siap simpan ke kolom JSON `classification_details`."""
        return {
            "reason": self.reason,
            "ingredients_detected": self.ingredients,
            "coverage": round(self.coverage, 3),
            "has_marker": self.has_marker,
        }


def _coverage(text: str, matcher: LexiconMatcher) -> float:
    """Porsi karakter ternormalisasi yang dikenali lexicon.

    Rentang dari `match_spans` sudah berada di koordinat teks ternormalisasi,
    jadi panjangnya bisa langsung dibandingkan dengan panjang teks itu.
    """
    normalized = normalize_for_match(text)
    if not normalized:
        return 0.0

    covered = sum(end - start for start, end, _canonical in matcher.match_spans(text))
    return covered / len(normalized)


def _reject(reason: str, ingredients: int, coverage: float, has_marker: bool) -> IngredientCheck:
    return IngredientCheck(
        ok=False,
        reason=reason,
        message=REASON_MESSAGES[reason],
        ingredients=ingredients,
        coverage=coverage,
        has_marker=has_marker,
    )


def check_ingredient_list(
    raw_text: str,
    matcher: LexiconMatcher,
    ocr_confidence: float | None,
) -> IngredientCheck:
    """Nilai apakah teks OCR layak dianalisis sebagai daftar bahan INCI.

    Args:
        raw_text: gabungan teks hasil OCR.
        matcher: matcher lexicon yang dipakai serving.
        ocr_confidence: rata-rata rec_score dalam 0-100, atau None bila kosong.
    """
    text = (raw_text or "").strip()

    if not text or (ocr_confidence is not None and ocr_confidence < MIN_OCR_CONFIDENCE):
        return _reject("unreadable", 0, 0.0, False)

    block, has_marker = extract_ingredients_block(text)
    target = block or text

    ingredients = len(matcher.extract(target))
    coverage = _coverage(target, matcher)

    if ingredients == 0:
        reason = "not_inci" if has_marker else "no_ingredients"
        return _reject(reason, ingredients, coverage, has_marker)

    if not has_marker and ingredients < MIN_INGREDIENTS:
        return _reject("no_ingredients", ingredients, coverage, has_marker)

    min_coverage = (
        MIN_COVERAGE_WITH_MARKER if has_marker else MIN_COVERAGE_WITHOUT_MARKER
    )
    if coverage < min_coverage:
        return _reject("not_inci", ingredients, coverage, has_marker)

    return IngredientCheck(
        ok=True,
        reason=None,
        message=None,
        ingredients=ingredients,
        coverage=coverage,
        has_marker=has_marker,
    )
