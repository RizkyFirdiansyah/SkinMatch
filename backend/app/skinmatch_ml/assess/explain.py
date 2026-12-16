"""Ubah hasil penilaian menjadi kalimat yang bisa dibaca pengguna.

Teks di sini sengaja tidak memakai kata "akurasi" atau "diagnosis". Sistem hanya
membandingkan bukti bahan dengan produk lain di katalog.
"""

from __future__ import annotations

from typing import Any

BAND_TEXT = {
    "cocok": "cocok",
    "perlu_perhatian": "cukup cocok, dengan beberapa catatan",
    "tidak_cocok": "kurang cocok",
    "sangat_tidak_cocok": "sangat tidak dianjurkan",
    "tidak_cukup_bukti": "belum bisa dipastikan",
}


def build_explanation(result: dict[str, Any]) -> str:
    """Satu kalimat inti, menyebut alasan utama."""
    skin = result["skin_type"]
    band = result["band"]
    hero = result["evidence"]["hero"]
    risky = result["evidence"]["risky"]

    if band == "tidak_cukup_bukti":
        return (
            f"Komposisi yang terbaca belum cukup dikenali (hanya "
            f"{result['coverage']:.0%} bahan ada di tabel aturan), sehingga kecocokan "
            f"untuk kulit {skin} belum bisa dinilai."
        )

    parts = [f"Untuk kulit {skin}, formula ini {BAND_TEXT[band]}."]
    if hero:
        parts.append(
            "Bahan yang mendukung: "
            + ", ".join(item["name"] for item in hero[:3])
            + "."
        )
    if risky:
        parts.append(
            "Bahan yang perlu diperhatikan: "
            + ", ".join(item["name"] for item in risky[:3])
            + "."
        )
    parts.append(
        "Penilaian ini membandingkan formula dengan produk lain di katalog, "
        "bukan diagnosis medis."
    )
    return " ".join(parts)


def build_warnings(result: dict[str, Any], limit: int = 5) -> list[str]:
    """Peringatan singkat, dipakai langsung oleh UI."""
    warnings: list[str] = []
    evidence = result["evidence"]

    if result.get("soap_system"):
        warnings.append(
            "Produk berbasis sabun (pH tinggi). Sabun mengangkat minyak alami kulit, "
            "sehingga kurang cocok untuk kulit kering atau sensitif."
        )

    interactions = result.get("interactions")
    if interactions:
        acids = ", ".join(interactions.get("aha_bha", []))
        retinoids = ", ".join(interactions.get("retinoid", []))
        warnings.append(
            f"Hindari penggunaan bersamaan: kandungan AHA/BHA ({acids}) dan "
            f"Retinol ({retinoids}) dapat meningkatkan risiko iritasi. "
            "Gunakan pada waktu berbeda."
        )

    if result["band"] == "tidak_cukup_bukti":
        warnings.append(
            "Sebagian besar bahan tidak dikenali sistem, jadi hasil ini belum dapat "
            "diandalkan. Coba pindai ulang dengan pencahayaan lebih baik."
        )

    risky = evidence["risky"]
    if risky:
        names = ", ".join(item["name"] for item in risky[:limit])
        extra = len(risky) - limit
        suffix = f" (+{extra} bahan lain)" if extra > 0 else ""
        warnings.append(
            f"Bahan yang perlu diperhatikan untuk kulit {result['skin_type']}: {names}{suffix}."
        )

    irritants = evidence["irritants"]
    if irritants:
        names = ", ".join(item["name"] for item in irritants[:limit])
        warnings.append(f"Bahan yang berpotensi mengiritasi atau memicu alergi: {names}.")

    return warnings


def build_recommendations(result: dict[str, Any]) -> str:
    band = result["band"]
    if band == "cocok":
        return (
            "Produk ini di atas rata-rata katalog untuk tipe kulit Anda. Tetap "
            "perhatikan bahan yang disebut di peringatan, dan hentikan pemakaian "
            "bila muncul reaksi."
        )
    if band == "perlu_perhatian":
        return (
            "Formula ini biasa saja untuk tipe kulit Anda: ada bahan yang membantu, "
            "tetapi ada juga yang perlu diwaspadai. Pertimbangkan uji di area kecil "
            "sebelum dipakai rutin."
        )
    if band == "tidak_cocok":
        return (
            "Formula ini di bawah rata-rata katalog untuk tipe kulit Anda. Bila tetap "
            "ingin mencoba, lakukan uji tempel (patch test) lebih dulu."
        )
    if band == "sangat_tidak_cocok":
        return (
            "Jangan gunakan produk ini bersamaan dengan retinoid atau bahan aktif "
            "lain yang mengiritasi. Konsultasikan dengan tenaga kesehatan bila ragu."
        )
    return (
        "Data komposisi belum cukup untuk memberi saran. Pindai ulang bagian daftar "
        "bahan dengan lebih jelas."
    )


def to_contract(result: dict[str, Any]) -> dict[str, Any]:
    """Bentuk balasan yang sudah dipakai aplikasi Flutter (tanpa ubah klien).

    Kunci `result` sengaja tetap hanya "cocok"/"tidak_cocok" karena klien
    menolak nilai lain. Informasi tambahan ditaruh di dalam `details`.

    PENTING untuk lapisan API: kalau `insufficient_evidence` bernilai True,
    jangan tampilkan verdict. Panggil jalur penolakan (`status=invalid`) dan
    minta pengguna memindai ulang — sama seperti `check_ingredient_list`.
    Kontrak biner tidak bisa menyatakan "tidak tahu".
    """
    warnings = build_warnings(result)
    details: dict[str, Any] = {
        "explanation": build_explanation(result),
        "ingredients_analysis": {
            "hero": result["evidence"]["hero"],
            "safe": result["evidence"]["safe"],
            "risky": result["evidence"]["risky"],
            "irritants": result["evidence"]["irritants"],
            "unknown": result["evidence"]["unknown"],
        },
        "warnings": warnings,
        "recommendations": build_recommendations(result),
        # Tambahan (diabaikan klien lama, dipakai untuk audit & laporan):
        "band": result["band"],
        "interactions": result.get("interactions"),
        "coverage": result["coverage"],
        "risk": result["risk"],
        "benefit": result["benefit"],
        "percentile": result["percentile"],
        "per_skin": result["per_skin"],
        "insufficient_evidence": result.get("insufficient_evidence", False),
    }
    if result.get("insufficient_evidence"):
        details["needs_rescan"] = True
        details["warnings"] = [
            "Komposisi tidak cukup dikenali sistem. Pindai ulang bagian daftar "
            "bahan dengan pencahayaan lebih baik."
        ] + warnings

    return {
        "result": result["result"],
        "result_code": 0 if result["result"] == "cocok" else 1,
        "confidence": result["confidence"],
        "details": details,
    }
