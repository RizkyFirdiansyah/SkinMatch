#!/usr/bin/env python3
"""Nilai OCR dan ekstraksi pada gold standard (foto asli).

Membaca anotasi final + laporan OCR, lalu menghitung:

  - **CER/WER** blok komposisi per foto (bukan seluruh teks kemasan),
  - **precision/recall ekstraksi** bahan dari teks OCR dibanding daftar anotasi,
  - **selisih berpasangan** tiap kondisi terhadap `jelas` pada produk yang sama.

Kenapa berpasangan: perbedaan panjang/istilah daftar bahan antar produk
menghilangkan efek kondisi. Dengan produk yang sama, selisih CER antar kondisi
adalah efek kondisi foto.

Klasifikasi jenis kulit **tidak** dinilai di sini: anotasi gold standard hanya
memuat daftar bahan, dan label jenis kulit tidak bisa diturunkan dari foto.

Pemakaian:
    .venv\\Scripts\\python.exe scripts/evaluate_end_to_end.py
    .venv\\Scripts\\python.exe scripts/evaluate_end_to_end.py --use-drafts
"""

from __future__ import annotations

import argparse
import json
import statistics
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "src"))
sys.path.insert(0, str(REPO_ROOT / "scripts"))

from _gold_common import CONDITIONS, default_report  # noqa: E402
from skinmatch_ml.ocr.evaluate import (  # noqa: E402
    character_error_rate,
    grade_cer,
    word_error_rate,
)
from skinmatch_ml.ocr.section import extract_ingredients_block  # noqa: E402
from skinmatch_ml.text.extract import normalize_for_match  # noqa: E402
from skinmatch_ml.text.fuzzy import FuzzyLexiconMatcher  # noqa: E402

LEXICON = REPO_ROOT / "data" / "lexicon" / "lexicon_v1.csv"
ALIAS = REPO_ROOT / "data" / "lexicon" / "alias_v1.csv"


def _bentuk_gt(item: str, matcher) -> str:
    """Bentuk pembanding untuk satu item anotasi.

    `ingredients_list` adalah transkripsi manusia, sedangkan prediksi sudah
    berbentuk kanonik lexicon. Membandingkan keduanya apa adanya membuat
    pasangan yang sebenarnya sama dihitung dua kali: `water` (acuan) vs `aqua`
    (prediksi) menjadi satu FP + satu FN. Karena itu acuan dikanonikkan dengan
    pencocokan **persis** saja (tanpa fuzzy), sehingga tidak ada toleransi baru
    yang menguntungkan OCR.
    """
    normalized = normalize_for_match(item)
    if not normalized:
        return ""
    exact = matcher.exact
    if normalized in exact.mapping:
        return normalize_for_match(exact.mapping[normalized])
    spans = exact.match_spans(item)
    kanonik = {normalize_for_match(canonical) for _s, _e, canonical in spans}
    tertutup = sum(end - start for start, end, _c in spans)
    if len(kanonik) == 1 and tertutup >= 0.8 * len(normalized):
        return next(iter(kanonik))
    return normalized


def baris_untuk(annotation: dict, record: dict, matcher) -> dict:
    """Satu baris penilaian untuk satu foto."""
    referensi, _ = extract_ingredients_block(annotation["ingredients_text"])
    hipotesis, ada_penanda = extract_ingredients_block(record.get("text", ""))

    gt = {
        bentuk
        for item in annotation.get("ingredients_list", [])
        if str(item).strip() and (bentuk := _bentuk_gt(str(item), matcher))
    }
    prediksi = {normalize_for_match(x) for x in matcher.extract(hipotesis)}

    tp = len(gt & prediksi)
    fp = len(prediksi - gt)
    fn = len(gt - prediksi)
    precision = tp / (tp + fp) if (tp + fp) else 0.0
    recall = tp / (tp + fn) if (tp + fn) else 0.0

    return {
        "product": annotation["id"],
        "file": record["file"],
        "condition": record.get("condition"),
        "readability": record.get("readability", "?"),
        "cer": round(character_error_rate(referensi, hipotesis), 4),
        "wer": round(word_error_rate(referensi, hipotesis), 4),
        "precision": round(precision, 3),
        "recall": round(recall, 3),
        "tp": tp,
        "n_gt": len(gt),
        "n_pred": len(prediksi),
        "marker_found": ada_penanda,
    }


def ringkas(rows: list[dict]) -> dict:
    """Agregasi per kondisi + selisih berpasangan terhadap `jelas`."""
    hasil: dict = {"per_condition": {}, "paired_delta": {}}

    for condition in CONDITIONS:
        subset = [row for row in rows if row["condition"] == condition]
        if not subset:
            continue
        cers = sorted(row["cer"] for row in subset)
        tp = sum(row["tp"] for row in subset)
        n_pred = sum(row["n_pred"] for row in subset)
        tp_recall = tp
        n_gt = sum(row["n_gt"] for row in subset)
        hasil["per_condition"][condition] = {
            "n": len(subset),
            "cer_median": round(statistics.median(cers), 4),
            "cer_p25": round(cers[len(cers) // 4], 4),
            "cer_p75": round(cers[(3 * len(cers)) // 4], 4),
            "wer_median": round(statistics.median(row["wer"] for row in subset), 4),
            "extraction_precision": round(tp / n_pred, 3) if n_pred else 0.0,
            "extraction_recall": round(tp_recall / n_gt, 3) if n_gt else 0.0,
            "grade": grade_cer(statistics.median(cers)),
            "readability": {
                status: sum(1 for row in subset if row["readability"] == status)
                for status in ("penuh", "sebagian", "tidak", "?")
                if any(row["readability"] == status for row in subset)
            },
        }

    per_produk: dict[str, dict[str, list[float]]] = {}
    for row in rows:
        per_produk.setdefault(row["product"], {}).setdefault(
            row["condition"], []
        ).append(row["cer"])
    for product_id, nilai in sorted(per_produk.items()):
        if "jelas" not in nilai:
            continue
        jelas = statistics.median(nilai["jelas"])
        for condition, cers in nilai.items():
            if condition == "jelas":
                continue
            hasil["paired_delta"].setdefault(condition, []).append(
                round(statistics.median(cers) - jelas, 4)
            )
    hasil["paired_delta"] = {
        condition: {
            "n_pairs": len(values),
            "median_delta": round(statistics.median(values), 4),
        }
        for condition, values in hasil["paired_delta"].items()
    }
    return hasil


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gold-dir", type=Path, default=REPO_ROOT / "eval" / "gold")
    parser.add_argument("--report", type=Path, default=None)
    parser.add_argument("--use-drafts", action="store_true")
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args()

    try:
        report_path = args.report or default_report(args.gold_dir)
    except FileNotFoundError as exc:
        print(f"[GAGAL] {exc}")
        return 2

    folder = args.gold_dir / "annotations"
    if args.use_drafts:
        folder = folder / "_draft"
    files = sorted(folder.glob("*.json"))
    if not files:
        print(f"[KOSONG] Tidak ada anotasi di {folder}")
        print("          Lihat eval/gold/README.md untuk alurnya.")
        return 1

    report = json.loads(report_path.read_text(encoding="utf-8"))
    records = {row["file"]: row for row in report.get("records", [])}
    matcher = FuzzyLexiconMatcher.from_files(LEXICON, ALIAS)

    rows: list[dict] = []
    dilewati: list[str] = []
    dikecualikan: list[str] = []
    for path in files:
        annotation = json.loads(path.read_text(encoding="utf-8"))
        if str(annotation.get("status", "")).lower() == "excluded":
            dikecualikan.append(path.stem)
            continue
        for photo in annotation.get("photos", []):
            record = records.get(photo["file"])
            if record is None:
                dilewati.append(photo["file"])
                continue
            record = {**record, "readability": photo.get("readability", "?")}
            rows.append(baris_untuk(annotation, record, matcher))

    if not rows:
        print("[KOSONG] Tidak ada foto yang punya data OCR. Jalankan run_gold_ocr.py.")
        return 1

    hasil = ringkas(rows)
    hasil["meta"] = {
        "report": str(report_path.relative_to(REPO_ROOT)).replace("\\", "/"),
        "annotations": str(folder.relative_to(REPO_ROOT)).replace("\\", "/"),
        "draft_mode": bool(args.use_drafts),
        "n_products": len({row["product"] for row in rows}),
        "n_photos": len(rows),
        "skipped": dilewati,
        "excluded_products": dikecualikan,
        "warning": (
            "Mode draft: teks anotasi berasal dari OCR, sehingga CER mengukur "
            "konsistensi pemotongan, bukan akurasi. Jangan dikutip."
            if args.use_drafts
            else ""
        ),
    }

    print("=" * 74)
    print("EVALUASI END-TO-END PADA FOTO ASLI")
    print("=" * 74)
    print(f"Anotasi : {hasil['meta']['annotations']}")
    print(f"Produk  : {hasil['meta']['n_products']} · foto dinilai: {len(rows)}")
    if dilewati:
        print(f"Dilewati: {len(dilewati)} foto tanpa data OCR")
    if dikecualikan:
        print(f"Dikecualikan: {len(dikecualikan)} produk ({', '.join(dikecualikan)})")
    if args.use_drafts:
        print("\n[PERINGATAN] mode draft: angka ini TIDAK boleh dikutip.")

    print("\nPER KONDISI")
    print(
        f"{'kondisi':<13}{'n':>3}{'CER med':>9}{'p25':>7}{'p75':>7}"
        f"{'WER':>7}{'P':>7}{'R':>7}  status"
    )
    for condition, item in hasil["per_condition"].items():
        print(
            f"{condition:<13}{item['n']:>3}{item['cer_median']:>9.3f}"
            f"{item['cer_p25']:>7.3f}{item['cer_p75']:>7.3f}"
            f"{item['wer_median']:>7.3f}{item['extraction_precision']:>7.3f}"
            f"{item['extraction_recall']:>7.3f}  {item['grade']}"
        )

    if hasil["paired_delta"]:
        print("\nSELISIH BERPASANGAN TERHADAP 'jelas' (produk yang sama)")
        for condition, item in hasil["paired_delta"].items():
            print(
                f"  {condition:<13} n={item['n_pairs']:>2}  "
                f"delta CER median {item['median_delta']:+.3f}"
            )

    print("\nGATE (SPEC-ML §9.1)")
    jelas = hasil["per_condition"].get("jelas")
    gabungan = [
        row for row in rows if row["condition"] in ("redup", "miring", "glare")
    ]
    if jelas:
        lulus = jelas["cer_median"] < 0.05
        print(f"  CER jelas < 0,05        : {jelas['cer_median']:.3f} -> "
              f"{'LULUS' if lulus else 'BELUM'}")
    if gabungan:
        cer_gabungan = statistics.median(row["cer"] for row in gabungan)
        lulus = cer_gabungan < 0.25
        print(f"  CER kondisi sulit < 0,25: {cer_gabungan:.3f} -> "
              f"{'LULUS' if lulus else 'BELUM'}")
    semua = rows
    tp = sum(row["tp"] for row in semua)
    n_pred = sum(row["n_pred"] for row in semua)
    tp_rec = tp
    n_gt = sum(row["n_gt"] for row in semua)
    p_all = tp / n_pred if n_pred else 0.0
    r_all = tp_rec / n_gt if n_gt else 0.0
    print(f"  Ekstraksi P >= 0,85     : {p_all:.3f} -> {'LULUS' if p_all >= 0.85 else 'BELUM'}")
    print(f"  Ekstraksi R >= 0,80     : {r_all:.3f} -> {'LULUS' if r_all >= 0.80 else 'BELUM'}")

    out_path = args.out or report_path.parent / (
        "eval_draft.json" if args.use_drafts else "eval_final.json"
    )
    out_path.write_text(
        json.dumps({"rows": rows, **hasil}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"\nRincian: {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
