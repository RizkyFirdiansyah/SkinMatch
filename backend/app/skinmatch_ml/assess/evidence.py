"""Bukti per bahan: bahan -> dampak untuk tiap tipe kulit.

Ide sederhananya
---------------
Setiap bahan punya "fungsi" (pelembap, pengawet, pewangi, ...). Dari fungsi itu
kita tahu ia membantu atau mengganggu tipe kulit tertentu. Contoh:
  - glycerin  (humektan)  -> membantu kulit Kering
  - parfum    (pewangi)   -> mengganggu kulit Sensitif
  - alcohol denat         -> mengeringkan, mengganggu Kering & Sensitif

Semua aturan di sini berasal dari `data/rules/ingredient_rules.json` yang sudah
ada di proyek, ditambah tabel peta fungsi di bawah. Tidak ada label produk yang
dipakai, jadi tidak ada aturan yang "dipelajari" dari data berlabel.

Batas yang harus disebut di laporan: ini sistem aturan (expert system), bukan
model yang belajar dari contoh. Kekuatannya: bisa diaudit per baris. Kelemahannya:
kualitasnya bergantung pada kelengkapan tabel aturan.
"""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any

# Urutan mengikat, mengikuti istilah yang dipakai aplikasi (bukan label model lama).
SKIN_TYPES: tuple[str, ...] = ("Normal", "Kering", "Sensitif", "Berminyak")

# Bobot menurut posisi di daftar INCI: bahan awal = konsentrasi lebih tinggi.
POSITION_WEIGHTS: tuple[float, ...] = (1.0, 1.0, 1.0, 1.0, 1.0)
TAIL_WEIGHT = 0.6
TAIL_CUTOFF = 15
REST_WEIGHT = 0.3

# Peta fungsi -> dampak. Angka = kekuatan bukti (bukan probabilitas).
# Positif = membantu, negatif = mengganggu.
FUNCTION_EFFECTS: tuple[dict[str, Any], ...] = (
    {
        "keys": ("humektan", "humectant"),
        "label": "menarik air (humektan)",
        "delta": {"Kering": 0.7, "Normal": 0.2},
    },
    {
        "keys": ("emolien", "emollient", "oklusif", "occlusive", "pelunak"),
        "label": "melembutkan & menahan air (emolien)",
        "delta": {"Kering": 0.8},
    },
    {
        "keys": ("penenang", "soothing", "menenangkan", "anti-inflamasi"),
        "label": "menenangkan kulit",
        "delta": {"Sensitif": 0.8},
    },
    {
        "keys": ("barrier", "seramid", "ceramide", "kolesterol", "cholesterol"),
        "label": "memperbaiki lapisan pelindung kulit",
        "delta": {"Sensitif": 0.7, "Kering": 0.4},
    },
    {
        "keys": ("antioksidan", "antioxidant"),
        "label": "antioksidan",
        "delta": {"Normal": 0.3},
    },
    {
        "keys": ("tabir surya", "uv filter", "sunscreen", "spf"),
        "label": "melindungi dari sinar UV",
        "delta": {"Normal": 0.4},
    },
    {
        "keys": ("anti-acne", "benzoyl", "salicylic", "asam salisilat"),
        "label": "membantu jerawat & pori tersumbat",
        "delta": {"Berminyak": 0.8, "Sensitif": -0.3},
    },
    {
        "keys": ("pencerah", "brightening", "niacinamide", "arbutin"),
        "label": "mencerahkan & meratakan warna kulit",
        "delta": {"Normal": 0.3},
    },
    {
        "keys": ("eksfolian", "exfoliant", "aha", "bha"),
        "label": "mengelupas sel kulit mati (eksfolian)",
        "delta": {"Berminyak": 0.6, "Sensitif": -0.5},
    },
    {
        "keys": ("retinoid", "retinol"),
        "label": "merangsang peremajaan kulit (retinoid)",
        "delta": {"Normal": 0.3, "Sensitif": -0.4},
    },
    # ---- yang mengganggu ----
    {
        "keys": ("pewangi", "fragrance", "parfum"),
        "label": "pewangi",
        "delta": {"Sensitif": -0.7},
    },
    {
        "keys": ("alkohol pengering", "denatured", "denat"),
        "label": "alkohol pengering",
        "delta": {"Kering": -0.7, "Sensitif": -0.5},
    },
    {
        "keys": ("surfaktan keras", "surfactant"),
        "label": "surfaktan pembersih kuat",
        "delta": {"Kering": -0.6, "Sensitif": -0.5},
    },
    {
        "keys": ("komedogenik", "comedogenic"),
        "label": "berpotensi menyumbat pori",
        "delta": {"Berminyak": -0.9},
    },
    {
        "keys": ("iritatif", "iritasi", "irritant"),
        "label": "berpotensi mengiritasi",
        "delta": {"Sensitif": -0.8},
    },
    {
        "keys": ("allergen", "alergi", "alergen"),
        "label": "pemicu alergi",
        "delta": {"Sensitif": -0.7},
    },
)

# Bahan aktif yang manfaatnya sudah dikenal luas, dipetakan per tipe kulit.
#
# Kenapa tabel terpisah: tabel 443 aturan di `ingredient_rules.json` adalah tabel
# RISIKO (dibuat untuk memperingatkan), bukan tabel manfaat. Tanpa tabel ini,
# sistem hanya tahu "bahan berbahaya" dan tidak pernah bisa menyebut "cocok".
#
# Sumber: fungsi bahan yang tercatat di INCIDecoder / Paula's Choice / CosDNA,
# diringkas ke bentuk angka. Ini penilaian pakar, bukan hasil belajar dari data.
# Setiap baris bisa diaudit; kalau tim tidak setuju, ubah angkanya di sini.
BENEFIT_BY_INGREDIENT: dict[str, dict[str, float]] = {
    # --- melembapkan & memperbaiki lapisan pelindung (kulit kering) ---
    "glycerin": {"Kering": 0.8, "Normal": 0.3, "Berminyak": 0.2},
    "hyaluronic acid": {"Kering": 0.8, "Normal": 0.3},
    "sodium hyaluronate": {"Kering": 0.8, "Normal": 0.3},
    "hydrolyzed hyaluronic acid": {"Kering": 0.7},
    "panthenol": {"Kering": 0.6, "Sensitif": 0.7},
    "urea": {"Kering": 0.7},
    "squalane": {"Kering": 0.7, "Normal": 0.2},
    "ceramide np": {"Kering": 0.7, "Sensitif": 0.8},
    "ceramide ap": {"Kering": 0.7, "Sensitif": 0.8},
    "ceramide eop": {"Kering": 0.7, "Sensitif": 0.8},
    "cholesterol": {"Kering": 0.5, "Sensitif": 0.5},
    "betaine": {"Kering": 0.6, "Sensitif": 0.3},
    "trehalose": {"Kering": 0.6},
    "propanediol": {"Kering": 0.5},
    "butylene glycol": {"Kering": 0.4},
    "butyrospermum parkii (shea) butter": {"Kering": 0.7},
    "petrolatum": {"Kering": 0.7},
    "aloe barbadensis leaf juice": {"Kering": 0.5, "Sensitif": 0.5},
    # --- mengontrol minyak & jerawat (kulit berminyak) ---
    "niacinamide": {"Berminyak": 0.8, "Normal": 0.4, "Sensitif": 0.3},
    "salicylic acid": {"Berminyak": 0.9},
    "zinc pca": {"Berminyak": 0.8},
    "glycolic acid": {"Berminyak": 0.6, "Normal": 0.4},
    "lactic acid": {"Berminyak": 0.5, "Kering": 0.3},
    "azelaic acid": {"Berminyak": 0.7, "Sensitif": 0.3},
    "adapalene": {"Berminyak": 0.8},
    "melaleuca alternifolia (tea tree) leaf oil": {"Berminyak": 0.6},
    "kaolin": {"Berminyak": 0.6},
    "bentonite": {"Berminyak": 0.5},
    "sulfur": {"Berminyak": 0.6},
    "hamamelis virginiana (witch hazel) water": {"Berminyak": 0.4},
    "camellia sinensis leaf extract": {"Berminyak": 0.4, "Sensitif": 0.4, "Normal": 0.3},
    # --- menenangkan & memperkuat barrier (kulit sensitif) ---
    "centella asiatica extract": {"Sensitif": 0.8},
    "madecassoside": {"Sensitif": 0.8},
    "bisabolol": {"Sensitif": 0.7},
    "allantoin": {"Sensitif": 0.6, "Kering": 0.4},
    "avena sativa (oat) kernel extract": {"Sensitif": 0.7},
    "colloidal oatmeal": {"Sensitif": 0.8},
    "glycyrrhiza glabra (licorice) root extract": {"Sensitif": 0.5, "Normal": 0.3},
    # --- mencerahkan & anti-aging (kulit normal) ---
    "ascorbic acid": {"Normal": 0.7},
    "tocopherol": {"Normal": 0.4},
    "retinol": {"Normal": 0.7},
    "palmitoyl tripeptide-1": {"Normal": 0.5},
    "palmitoyl tetrapeptide-7": {"Normal": 0.5},
    "adenosine": {"Normal": 0.4},
}

# Alergen pewangi yang diakui EU Regulation 1223/2009 Annex III.
#
# Kenapa perlu aturan tambahan: 25 aturan "semua tipe" yang ada isinya pengawet
# langka, sehingga untuk kulit Normal sistem hampir tidak pernah menemukan
# risiko (96% produk dianggap "cocok"). Padahal pewangi adalah penyebab alergi
# kontak kosmetik yang paling sering. Bobotnya sengaja sedang (bukan -1,0):
# satu pewangi tidak langsung menjatuhkan verdict, tetapi beberapa sekaligus
# akan. Angka ini penilaian pakar dan bisa diubah di satu tempat ini.
UNIVERSAL_ALLERGENS: frozenset[str] = frozenset({
    "parfum",
    "linalool",
    "limonene",
    "geraniol",
    "citronellol",
    "eugenol",
    "citral",
    "benzyl salicylate",
    "benzyl alcohol",
    "coumarin",
    "hexyl cinnamal",
    "amyl cinnamal",
    "cinnamyl alcohol",
    "isoeugenol",
})
NORMAL_ALLERGEN_PENALTY = 0.4

# Sabun (minyak tersaponifikasi).
#
# Tabel 443 aturan tidak memuat satu pun bentuk sabun, sehingga `potassium
# cocoate`, `potassium palm kernelate`, dan `sodium cocoate` dinilai netral.
# Akibatnya sabun pembersih dinilai "cocok" untuk kulit kering.
#
# Ditemukan dari uji foto asli: 9 dari 32 produk gold adalah sabun, dan
# semuanya lolos untuk kulit kering. Secara kimia ini keliru: sabun ber-pH
# tinggi (9-10), mengangkat lipid kulit, dan meninggalkan rasa kering.
SOAP_PATTERN = re.compile(
    r"^(potassium|sodium)\s+("
    r"cocoate|palm kernelate|palmate|tallowate|stearate|laurate|myristate|"
    r"olivate|babassuate|sunflowerate|canolate|shea butterate|soyate"
    r")$"
)
SOAP_PENALTY: dict[str, float] = {"Kering": -0.8, "Sensitif": -0.6}

# Saklar untuk perbandingan sebelum/sesudah di notebook. Jangan dimatikan
# di produksi: aturan ini memperbaiki 9 dari 32 produk gold.
SOAP_RULES_ENABLED = True

# Iritan universal: berlaku untuk SEMUA tipe, termasuk Normal.
#
# Ditemukan dari perbandingan dengan penilai independen: sistem meloloskan
# produk dengan `alcohol denat` posisi 2 dan `menthol` untuk kulit Normal.
# Alkohol denat mengeringkan dan merusak barrier; mentol mengiritasi.
UNIVERSAL_IRRITANTS: dict[str, float] = {
    "alcohol denat": 0.7,
    "alcohol": 0.5,
    "menthol": 0.5,
    "mint": 0.4,
}

# Asam eksfolian: mengeringkan kulit kering.
# Catatan: `lactic acid` TIDAK dimasukkan karena pada kadar leave-on ia bekerja
# sebagai humektan; `ascorbic acid` juga tidak, karena perannya antioksidan.
EXFOLIANT_KERING_RISK: dict[str, float] = {
    "salicylic acid": 0.8,
    "glycolic acid": 0.8,
    "gluconolactone": 0.8,
    "malic acid": 0.8,
    "tartaric acid": 0.8,
    "mandelic acid": 0.8,
}

# Bahan komedogenik yang hanya relevan pada produk TINGGAL DI KULIT.
#
# Kenapa dipisah: rating komedogenik diukur untuk produk leave-on. Pada produk
# bilas (cleanser), bahan ini dibilas sebelum sempat menyumbat pori, sehingga
# penalti untuk kulit berminyak harus diredam (lihat score.py).
COMEDOGENIC_LEAVE_ON: dict[str, float] = {
    "isopropyl palmitate": 0.7,
    "isopropyl myristate": 0.7,
    "isostearyl alcohol": 0.7,
    "butyl stearate": 0.6,
    "myristyl myristate": 0.6,
    "cocos nucifera (coconut) oil": 0.6,
    "coconut oil": 0.6,
    "wheat germ oil": 0.5,
}

# Bahan yang selalu layak ditandai sebagai "perlu perhatian" di UI.
IRRITANT_KEYS = ("iritatif", "iritasi", "allergen", "alergi", "komedogenik", "pemicu alergi")


def load_rules(path: str | Path) -> dict[str, dict[str, Any]]:
    """Muat tabel aturan; kunci huruf kecil agar pencocokan konsisten."""
    with Path(path).open("r", encoding="utf-8") as handle:
        payload = json.load(handle)
    rules = payload.get("rules")
    if not isinstance(rules, dict):
        raise ValueError(f"Tabel aturan tidak valid: {path}")
    return {str(k).strip().lower(): v for k, v in rules.items()}


def _position_weight(index: int) -> float:
    if index < len(POSITION_WEIGHTS):
        return POSITION_WEIGHTS[index]
    if index < TAIL_CUTOFF:
        return TAIL_WEIGHT
    return REST_WEIGHT


def ingredient_evidence(name: str, rules: dict[str, dict[str, Any]]) -> dict[str, Any]:
    """Hitung dampak satu bahan untuk keempat tipe kulit.

    Returns:
        {
          "name": ..., "known": bool, "function": str,
          "delta": {tipe: angka}, "reasons": [str], "irritant": bool
        }
    """
    key = name.strip().lower()
    rule = rules.get(key) or {}
    function = (rule.get("function") or "").strip()
    function_lower = function.lower()

    delta = {skin: 0.0 for skin in SKIN_TYPES}
    reasons: list[str] = []

    # 1) Risiko yang sudah tercatat eksplisit di tabel aturan.
    risk_types = [str(t).strip() for t in (rule.get("risk_skin_types") or [])]
    for skin in SKIN_TYPES:
        if skin in risk_types:
            delta[skin] -= 1.0
            reasons.append(f"tercatat berisiko untuk kulit {skin}")
    if "ALL" in {t.upper() for t in risk_types}:
        for skin in SKIN_TYPES:
            delta[skin] -= 0.5
        reasons.append("tercatat berisiko untuk semua tipe kulit")

    # 1b) Sabun: mengeringkan dan mengganggu barrier.
    if SOAP_RULES_ENABLED and SOAP_PATTERN.match(key):
        for skin, value in SOAP_PENALTY.items():
            delta[skin] = min(delta[skin], value)
        reasons.append("sabun (pH tinggi, mengangkat lipid kulit)")

    # 2) Dampak dari fungsi bahan. Positif dijumlahkan, negatif diambil yang
    #    terkuat saja supaya satu bahan tidak dihukum berkali-kali.
    for effect in FUNCTION_EFFECTS:
        if not any(word in function_lower for word in effect["keys"]):
            continue
        for skin, value in effect["delta"].items():
            if value >= 0:
                delta[skin] += value
            else:
                delta[skin] = min(delta[skin], value)
        reasons.append(effect["label"])

    # 2b) Iritan universal (alkohol denat, mentol): berlaku semua tipe.
    universal = UNIVERSAL_IRRITANTS.get(key)
    if universal:
        for skin in SKIN_TYPES:
            delta[skin] = min(delta[skin], -universal)
        reasons.append("iritan universal (alkohol/mentol)")

    # 2c) Asam eksfolian mengeringkan kulit kering.
    exfoliant = EXFOLIANT_KERING_RISK.get(key)
    if exfoliant:
        delta["Kering"] = min(delta["Kering"], -exfoliant)
        reasons.append("asam eksfolian (mengeringkan)")

    # 3) Alergen pewangi: berlaku untuk semua tipe. Kulit Normal tidak punya
    #    aturan risiko sendiri di tabel, jadi tanpa ini sistem tidak bisa
    #    membedakan produk sama sekali untuk tipe tersebut.
    if key in UNIVERSAL_ALLERGENS and delta["Normal"] > -NORMAL_ALLERGEN_PENALTY:
        delta["Normal"] = -NORMAL_ALLERGEN_PENALTY
        reasons.append("alergen pewangi (risiko alergi kontak)")

    # 4) Manfaat khusus per bahan (tabel pakar). Diambil yang lebih kuat, TIDAK
    #    dijumlahkan, supaya glycerin tidak dihitung dua kali (fungsi + nama).
    named = BENEFIT_BY_INGREDIENT.get(key) or {}
    boosted: list[str] = []
    for skin, value in named.items():
        if value > delta[skin]:
            delta[skin] = value
            boosted.append(skin)
    if boosted:
        reasons.append("bahan aktif pendukung untuk kulit " + ", ".join(sorted(boosted)))

    # Batasi supaya satu bahan tidak mendominasi seluruh penilaian.
    delta = {skin: max(-1.5, min(1.2, value)) for skin, value in delta.items()}

    return {
        "name": name,
        "known": bool(rule),
        "function": function or "belum ada di tabel aturan",
        "delta": delta,
        "reasons": reasons,
        "irritant": bool(function_lower) and any(k in function_lower for k in IRRITANT_KEYS),
    }
