"""Penilaian kecocokan bahan tanpa label (menggantikan klasifikasi supervised).

Isi paket:
    evidence.py  bahan -> dampak per tipe kulit (dari tabel aturan)
    score.py     produk -> skor, pita, dan bukti per bahan
    explain.py   hasil -> kalimat untuk UI + bentuk kontrak lama

Dipakai bersama oleh skrip latih, evaluasi, dan API. Jangan menyalin logika
perhitungan ke tempat lain supaya tidak terjadi selisih hasil.
"""

from .evidence import SKIN_TYPES, ingredient_evidence, load_rules
from .explain import build_explanation, build_recommendations, build_warnings, to_contract
from .score import assess, build_calibration, compute_components

__all__ = [
    "SKIN_TYPES",
    "assess",
    "build_calibration",
    "build_explanation",
    "build_recommendations",
    "build_warnings",
    "compute_components",
    "ingredient_evidence",
    "load_rules",
    "to_contract",
]
