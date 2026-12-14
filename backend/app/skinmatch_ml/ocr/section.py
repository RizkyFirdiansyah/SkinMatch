"""Pemotongan blok komposisi dari teks OCR.

Dipakai untuk dua hal yang harus konsisten:

1. membuat draft anotasi (`scripts/draft_annotations.py`), dan
2. menilai CER (`scripts/evaluate_end_to_end.py`).

Kalau keduanya memotong teks dengan cara berbeda, CER akan mengukur kesalahan
pemotongan, bukan kesalahan OCR.

Catatan keadilan penilaian: blok komposisi di kemasan biasanya diikuti teks lain
("MADE IN", nomor batch, alamat distributor, peringatan). Teks itu tidak termasuk
ground truth, sehingga harus dipotong juga — kalau tidak, CER membesar karena
informasi yang memang tidak dinilai.

Penanda akhir sengaja dibuat panjang dan mencakup bahasa Indonesia, karena
penyebab CER tinggi pada foto asli bukan salah baca OCR, melainkan ekor
kemasan yang ikut terbaca (lihat SPEC-ML §12.3).
"""

from __future__ import annotations

import re

# Penanda awal blok komposisi. "bahan" ditaruh paling akhir karena kata itu
# sering muncul lebih awal dalam kalimat pemasaran berbahasa Indonesia.
# `ingred[il]ents?` menampung salah baca OCR yang umum: "Ingredlents".
MARKER_AWAL = re.compile(
    r"\b(ingred[il]ents?|komposisi|composition|kandungan|bahan)\b",
    re.IGNORECASE,
)

# Penanda yang benar-benar menamai daftar bahan (bukan kata pemasaran).
def _is_strong_marker(marker: str) -> bool:
    return marker.startswith("ingred") or marker in {"komposisi", "composition"}

# Penanda akhir: apa pun setelah ini bukan bagian daftar bahan.
MARKER_AKHIR = re.compile(
    r"\b("
    # peringatan / petunjuk (Inggris & Indonesia)
    r"cautions?|warnings?|directions?|how to use|usage|petunjuk|peringatan|"
    r"perhatian|jauhkan|hindari|konsultasikan|pemakaian luar|cara pakai|"
    r"cara penggunaan|"
    # produksi / distribusi
    r"made in|manufactured|produced for|diproduksi|didistribusikan oleh|"
    r"distributed by|imported by|importir|distributor|"
    # identitas & administrasi
    r"expiration|exp date|expiry|exp\.|best before|mfd|nomor batch|batch no|"
    r"no\. registrasi|nomor registrasi|bpom|kode produksi|"
    r"net wt|net weight|netto|berat bersih|barcode|halal|"
    # kontak
    r"customer care|layanan konsumen|toll free|email|e-mail|www\.|phone|"
    r"telp|whatsapp"
    r")\b",
    re.IGNORECASE,
)


def _block_from(text: str, start: int) -> str:
    """Ambil blok mulai `start` sampai penanda akhir berikutnya."""
    sisa = text[start:]
    akhir = MARKER_AKHIR.search(sisa, pos=1)
    if akhir is not None:
        sisa = sisa[: akhir.start()]
    return sisa.strip(" ,;:-")


def _block_score(block: str, marker: str) -> tuple[int, bool, int]:
    """Pilih blok yang paling mirip daftar bahan.

    Daftar INCI dipisah koma, sedangkan kalimat pemasaran hampir tidak punya
    koma. Panjang blok jadi penentu terakhir saat koma sama-sama tidak ada.
    """
    return (block.count(","), _is_strong_marker(marker), len(block))


def find_block_start(text: str) -> int | None:
    """Indeks awal blok komposisi terbaik, atau None bila tidak ada penanda.

    Kata seperti "kandungan" dan "bahan" juga muncul di kalimat pemasaran
    sebelum daftar sebenarnya (mis. "Diperkaya kandungan ekstrak ..."), jadi
    semua kemunculan penanda dinilai, bukan hanya yang pertama.
    """
    best_start = None
    best_score = None
    for match in MARKER_AWAL.finditer(text):
        block = _block_from(text, match.start())
        score = _block_score(block, match.group(0).lower())
        if best_score is None or score > best_score:
            best_start, best_score = match.start(), score
    return best_start


def extract_ingredients_block(text: str) -> tuple[str, bool]:
    """Ambil blok komposisi saja.

    Returns:
        (teks_blok, penanda_ditemukan)
    """
    if not text:
        return "", False

    start = find_block_start(text)
    if start is not None:
        return _block_from(text, start), True

    # Tanpa penanda awal: tetap potong ekornya bila ada. Untuk teks acuan
    # (anotasi manusia) ini tidak mengubah apa pun karena teksnya sudah bersih.
    block = _block_from(text, 0)
    return block, False
