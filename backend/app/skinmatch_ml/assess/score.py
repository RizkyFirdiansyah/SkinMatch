"""Hitung penilaian kecocokan satu produk untuk satu tipe kulit.

Prinsip yang dipakai (hasil perbaikan dari versi pertama)
--------------------------------------------------------
1. RISIKO dan MANFAAT dihitung terpisah, tidak dijumlahkan jadi satu angka.
   Alasannya: "tidak punya bahan istimewa" BUKAN "tidak cocok". Versi lama
   menjumlahkan keduanya lalu memusatkan di median, sehingga separuh katalog
   otomatis jatuh di bawah rata-rata. Itu artefak, bukan sinyal.

2. Ambangnya ABSOLUT, bukan peringkat. Aturannya sederhana dan bisa diucapkan:
     - tidak ada bahan berisiko        -> tidak menghalangi
     - 1 bahan berisiko sedang         -> "perlu perhatian"
     - >= 2 bahan berisiko kuat        -> "tidak cocok"
   Distribusi hasil antar tipe kulit karena itu boleh berbeda. Perbedaan itu
   nyata (tabel aturan menandai 223 bahan untuk Sensitif, 0 untuk Normal) dan
   harus dilaporkan apa adanya, bukan dipaksa seragam.

3. Peringkat persentil tetap dihitung, tetapi hanya sebagai keterangan
   ("di atas 68% produk lain"), bukan sebagai penentu verdict.

4. Kalau bahan yang dikenali terlalu sedikit, sistem mengaku: "tidak cukup bukti".
"""

from __future__ import annotations

import math
from typing import Any, Iterable

from . import evidence as _evidence
from .evidence import (
    COMEDOGENIC_LEAVE_ON,
    SKIN_TYPES,
    _position_weight,
    ingredient_evidence,
    load_rules,
)

# Ambang keputusan (absolut). Semua nilai diberi jangkar "satu bahan", bukan
# dipilih supaya distribusinya cantik:
#   RISK_WARN   = 0,30  ~ satu bahan berisiko sedang di tengah daftar
#   RISK_BAD    = 0,63  ~ satu bahan berisiko kuat di awal daftar, atau dua sedang
#   BENEFIT_GOOD= 0,25  ~ satu bahan pendukung sedang di tengah daftar
RISK_BAD = 0.63
RISK_WARN = 0.30
BENEFIT_GOOD = 0.25

MIN_COVERAGE = 0.30

# Deteksi sabun tingkat PRODUK.
#
# Sebagian label menulis sabun sebagai asam lemak + hidroksida ("myristic acid,
# lauric acid, potassium hydroxide"), bukan sebagai garamnya ("potassium
# cocoate"). Per bahan, keduanya terlihat netral, sehingga sabun lolos untuk
# kulit kering. Kombinasi >= 2 asam lemak + hidroksida adalah penanda kuat
# bahwa produknya sabun (pH 9-10).
SOAP_FATTY_ACIDS: frozenset[str] = frozenset({
    "myristic acid",
    "lauric acid",
    "stearic acid",
    "palmitic acid",
    "coconut acid",
    "palm acid",
    "tallow acid",
})
SOAP_HYDROXIDES: frozenset[str] = frozenset({"potassium hydroxide", "sodium hydroxide"})
# Cukup besar untuk melewati ambang RISK_BAD (0,63) setelah pelunakan:
# Sabun memang kasus jelas, bukan kasus tipis.
SOAP_SYSTEM_PENALTY: dict[str, float] = {"Kering": 1.1, "Sensitif": 0.7}

# Interaksi bahan aktif yang tidak boleh dipakai bersamaan pada produk leave-on.
AHA_BHA_NAMES: frozenset[str] = frozenset({
    "glycolic acid",
    "lactic acid",
    "mandelic acid",
    "malic acid",
    "tartaric acid",
    "salicylic acid",
    "betaine salicylate",
})
RETINOID_NAMES: frozenset[str] = frozenset({
    "retinol",
    "retinal",
    "retinaldehyde",
    "tretinoin",
    "retinyl palmitate",
    "retinyl retinoate",
    "hydroxypinacolone retinoate",
})


def detect_interactions(ingredients: list[str]) -> dict[str, list[str]] | None:
    """Deteksi kombinasi AHA/BHA dengan retinoid pada satu formula."""
    names = [name.strip().lower() for name in ingredients]
    acids = sorted({name for name in names if name in AHA_BHA_NAMES})
    retinoids = sorted({name for name in names if name in RETINOID_NAMES})
    if acids and retinoids:
        return {"aha_bha": acids, "retinoid": retinoids}
    return None


# Surfaktan pembersih. Dipakai untuk mengenali produk BILAS (cleanser), yang
# berbeda perlakuan dari produk tinggal-di-kulit.
SURFACTANT_NAMES: frozenset[str] = frozenset({
    "sodium laureth sulfate",
    "sodium lauryl sulfate",
    "cocamidopropyl betaine",
    "sodium cocoyl isethionate",
    "sodium c14-16 olefin sulfonate",
    "decyl glucoside",
    "lauryl glucoside",
    "coco-glucoside",
    "sodium cocoyl glycinate",
    "potassium cocoyl glycinate",
    "disodium cocoyl glutamate",
    "sodium cocoamphoacetate",
    "disodium cocoamphodiacetate",
    "sodium lauroyl methyl isethionate",
    "lauryl hydroxysultaine",
    "sodium methyl lauroyl taurate",
    "sodium lauroyl sarcosinate",
    "sodium cocoyl alaninate",
    "sodium taurine cocoyl methyltaurate",
    "sodium taurine laurate",
    "sodium lauroyl methylamino propionate",
    "cetyl betaine",
    "lauryl betaine",
    "myristyl betaine",
    "sodium cocoate",
    "potassium cocoate",
})

# Produk bilas: penalti komedogenik untuk kulit berminyak diredam setengah,
# karena bahan tidak tinggal di kulit.
RINSE_OFF_DAMPING = 0.5
CLEANSER_TOP_WINDOW = 6


def detect_cleanser_system(ingredients: list[str]) -> bool:
    """True bila produk tampak pembersih (bilas), bukan produk tinggal-di-kulit."""
    if detect_soap_system(ingredients):
        return True
    names = [name.strip().lower() for name in ingredients[:CLEANSER_TOP_WINDOW]]
    return sum(1 for name in names if name in SURFACTANT_NAMES) >= 2


def detect_soap_system(ingredients: list[str]) -> bool:
    """True bila produk tampak sabun (asam lemak + hidroksida)."""
    names = [name.strip().lower() for name in ingredients]
    if not any(name in SOAP_HYDROXIDES for name in names):
        return False
    return sum(1 for name in names if name in SOAP_FATTY_ACIDS) >= 2

# Pelunakan: satu bahan berisiko kuat (bobot 1,0) memberi risiko ~0,63.
RISK_SOFTEN = 1.0
BENEFIT_SOFTEN = 0.8


def _saturate(total: float, soften: float) -> float:
    """Ubah jumlah bukti menjadi 0..1 tanpa pernah melewati 1."""
    return 1.0 - math.exp(-max(0.0, total) * soften)


def compute_components(ingredients: list[str], rules: dict) -> dict[str, Any]:
    """Hitung risiko, manfaat, dan cakupan untuk satu produk.

    Bukti dijumlahkan dalam satuan "satu bahan penuh di posisi pertama",
    jadi tidak dibagi jumlah bahan: 2 bahan berisiko memang lebih buruk
    daripada 1, dan itu tidak boleh hilang karena produknya panjang.
    """
    risk_total = {skin: 0.0 for skin in SKIN_TYPES}
    benefit_total = {skin: 0.0 for skin in SKIN_TYPES}
    known = 0
    counted = 0
    cleanser = detect_cleanser_system(ingredients)

    for index, name in enumerate(ingredients):
        weight = _position_weight(index)
        item = ingredient_evidence(name, rules)
        if item["known"]:
            known += 1
        for skin in SKIN_TYPES:
            value = item["delta"][skin]
            if value < 0:
                risk_total[skin] += -value * weight
            elif value > 0:
                benefit_total[skin] += value * weight
        # Komedogenik hanya berlaku pada produk yang tinggal di kulit.
        if not cleanser:
            extra = COMEDOGENIC_LEAVE_ON.get(name.strip().lower())
            if extra:
                risk_total["Berminyak"] += extra * weight
        if any(abs(v) > 1e-9 for v in item["delta"].values()):
            counted += 1

    # Produk bilas: penalti untuk kulit berminyak diredam (tidak tinggal di kulit).
    if cleanser:
        risk_total["Berminyak"] *= RINSE_OFF_DAMPING

    soap_system = _evidence.SOAP_RULES_ENABLED and detect_soap_system(ingredients)
    if soap_system:
        for skin, penalty in SOAP_SYSTEM_PENALTY.items():
            risk_total[skin] += penalty

    risk = {skin: round(_saturate(risk_total[skin], RISK_SOFTEN), 4) for skin in SKIN_TYPES}
    benefit = {skin: round(_saturate(benefit_total[skin], BENEFIT_SOFTEN), 4) for skin in SKIN_TYPES}
    net = {
        skin: round(benefit_total[skin] - risk_total[skin], 4) for skin in SKIN_TYPES
    }

    return {
        "risk": risk,
        "benefit": benefit,
        "net": net,
        "coverage": known / len(ingredients) if ingredients else 0.0,
        "informative_share": counted / len(ingredients) if ingredients else 0.0,
        "soap_system": soap_system,
        "cleanser_system": cleanser,
    }


def build_calibration(products: Iterable[list[str]], rules: dict) -> dict[str, Any]:
    """Simpan sebaran katalog untuk keperluan persentil + laporan.

    Tidak dipakai menentukan verdict; hanya untuk keterangan "di atas X% produk".
    """
    nets: dict[str, list[float]] = {skin: [] for skin in SKIN_TYPES}
    risks: dict[str, list[float]] = {skin: [] for skin in SKIN_TYPES}
    benefits: dict[str, list[float]] = {skin: [] for skin in SKIN_TYPES}
    coverage: list[float] = []

    for ingredients in products:
        comp = compute_components(ingredients, rules)
        coverage.append(comp["coverage"])
        for skin in SKIN_TYPES:
            nets[skin].append(comp["net"][skin])
            risks[skin].append(comp["risk"][skin])
            benefits[skin].append(comp["benefit"][skin])

    calibration: dict[str, Any] = {"n_products": len(coverage), "per_skin": {}}
    for skin in SKIN_TYPES:
        ordered = sorted(nets[skin])
        calibration["per_skin"][skin] = {
            "net_percentiles": [_quantile(ordered, p / 100) for p in range(0, 101)],
            "risk": _summarize(risks[skin]),
            "benefit": _summarize(benefits[skin]),
        }
    calibration["coverage"] = {
        **_summarize(coverage),
        "share_below_min": round(sum(1 for c in coverage if c < MIN_COVERAGE) / len(coverage), 4),
    }
    return calibration


def _summarize(values: list[float]) -> dict[str, float]:
    ordered = sorted(values)
    return {
        "median": round(_quantile(ordered, 0.5), 4),
        "p10": round(_quantile(ordered, 0.10), 4),
        "p90": round(_quantile(ordered, 0.90), 4),
    }


def _quantile(sorted_values: list[float], q: float) -> float:
    if not sorted_values:
        return 0.0
    if len(sorted_values) == 1:
        return float(sorted_values[0])
    pos = (len(sorted_values) - 1) * q
    low = int(math.floor(pos))
    high = int(math.ceil(pos))
    if low == high:
        return float(sorted_values[low])
    frac = pos - low
    return float(sorted_values[low] * (1 - frac) + sorted_values[high] * frac)


def _percentile(value: float, percentiles: list[float]) -> float:
    """Berapa persen katalog yang nilainya di bawah `value` (0..100)."""
    if not percentiles:
        return 50.0
    if value <= percentiles[0]:
        return 0.0
    if value >= percentiles[-1]:
        return 100.0
    for i in range(len(percentiles) - 1):
        lo, hi = percentiles[i], percentiles[i + 1]
        if lo <= value <= hi:
            if hi == lo:
                return float(i)
            return i + (value - lo) / (hi - lo)
    return 50.0


def assess(
    ingredients: list[str],
    skin_type: str,
    rules: dict,
    calibration: dict,
) -> dict[str, Any]:
    """Penilaian lengkap satu produk untuk satu tipe kulit pengguna."""
    skin = _normalize_skin(skin_type)
    comp = compute_components(ingredients, rules)

    per_skin: dict[str, Any] = {}
    for candidate in SKIN_TYPES:
        risk = comp["risk"][candidate]
        benefit = comp["benefit"][candidate]
        per_skin[candidate] = {
            "risk": risk,
            "benefit": benefit,
            "net": comp["net"][candidate],
            "percentile": round(
                _percentile(
                    comp["net"][candidate],
                    calibration["per_skin"][candidate]["net_percentiles"],
                ),
                1,
            ),
            "band": _band(risk, benefit),
        }

    chosen = per_skin[skin]
    band = chosen["band"]
    insufficient = comp["coverage"] < MIN_COVERAGE
    interactions = detect_interactions(ingredients)
    if insufficient:
        band = "tidak_cukup_bukti"
    elif interactions:
        band = "sangat_tidak_cocok"

    result = "cocok" if band in ("cocok", "perlu_perhatian") else "tidak_cocok"
    if band == "sangat_tidak_cocok":
        result = "sangat_tidak_cocok"
    confidence = _confidence(band, chosen["risk"], chosen["benefit"])
    evidence = _collect_evidence(ingredients, rules, skin)

    return {
        "skin_type": skin,
        "result": result,
        "band": band,
        "interactions": interactions,
        # Penting: "tidak_cukup_bukti" BUKAN "tidak cocok". Pemanggil wajib
        # memeriksa tanda ini dan meminta pengguna memindai ulang, bukan
        # menampilkan verdict negatif. Kontrak biner klien tidak bisa
        # menyatakan "tidak tahu", jadi keputusan ada di lapisan API.
        "insufficient_evidence": insufficient,
        "confidence": confidence,
        "risk": chosen["risk"],
        "benefit": chosen["benefit"],
        "percentile": chosen["percentile"],
        "coverage": round(comp["coverage"], 3),
        "soap_system": comp["soap_system"],
        "cleanser_system": comp["cleanser_system"],
        "per_skin": per_skin,
        "evidence": evidence,
    }


def _band(risk: float, benefit: float) -> str:
    if risk >= RISK_BAD:
        return "tidak_cocok"
    if risk >= RISK_WARN:
        return "perlu_perhatian"
    if benefit >= BENEFIT_GOOD:
        return "cocok"
    # Tidak ada risiko, tetapi juga tidak ada bahan pendukung: netral, bukan buruk.
    return "perlu_perhatian"


def _confidence(band: str, risk: float, benefit: float) -> float:
    """Keyakinan 50..90, bukan 99: tidak ada label, jadi tidak ada dasar untuk 99."""
    if band in ("tidak_cocok", "sangat_tidak_cocok"):
        margin = (risk - RISK_BAD) / max(1e-6, 1.0 - RISK_BAD)
    elif band == "cocok":
        margin = (benefit - BENEFIT_GOOD) / max(1e-6, 1.0 - BENEFIT_GOOD)
    elif band == "perlu_perhatian":
        margin = 0.25 + 0.5 * min(abs(risk - RISK_WARN) / max(1e-6, RISK_BAD - RISK_WARN), 1.0)
    else:
        return 50.0
    return round(50 + 40 * min(max(margin, 0.0), 1.0), 1)


def _normalize_skin(value: str) -> str:
    text = str(value or "").strip().lower()
    mapping = {
        "normal": "Normal",
        "kering": "Kering",
        "sensitif": "Sensitif",
        "berminyak": "Berminyak",
        "berminyak_berjerawat": "Berminyak",
    }
    return mapping.get(text, "Normal")


def _collect_evidence(ingredients: list[str], rules: dict, skin: str) -> dict[str, list[dict]]:
    """Pisahkan bahan menjadi pendukung, berisiko, pemicu iritasi, aman, tak dikenal."""
    hero: list[dict] = []
    risky: list[dict] = []
    irritants: list[dict] = []
    safe: list[dict] = []
    unknown: list[dict] = []

    for name in ingredients:
        item = ingredient_evidence(name, rules)
        display = name.strip().lstrip("+").strip() or name
        payload = {
            "name": display,
            "function": item["function"],
            "delta": round(item["delta"][skin], 2),
            "reasons": item["reasons"],
        }

        if not item["known"]:
            unknown.append({"name": display, "function": item["function"]})
            continue

        if item["irritant"]:
            irritants.append(payload)

        if item["delta"][skin] > 0.15:
            hero.append(payload)
        elif item["delta"][skin] < -0.15:
            risky.append(payload)
        else:
            safe.append({"name": display, "function": item["function"]})

    hero.sort(key=lambda x: x["delta"], reverse=True)
    risky.sort(key=lambda x: x["delta"])
    return {
        "hero": hero[:6],
        "risky": risky[:8],
        "irritants": irritants[:8],
        "safe": safe,
        "unknown": unknown,
    }
