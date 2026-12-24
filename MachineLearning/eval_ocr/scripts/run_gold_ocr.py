#!/usr/bin/env python3
"""Jalankan OCR pada seluruh foto gold standard dan simpan hasilnya.

Keluaran dipakai dua hal sekaligus:
  1. **Pengukuran latency nyata** per kondisi (bukan sintetis).
  2. **Bahan draft anotasi** — `scripts/draft_annotations.py` membaca laporan
     ini, sehingga OCR tidak dijalankan dua kali.

Gambar diperkecil lebih dulu ke `--max-side` (default 1280 px), sesuai kontrak
klien di SPEC-ML §10 (`maxWidth: 1280`). Tanpa ini, biaya rekognisi meledak
mengikuti jumlah baris x resolusi asli: satu foto 2290 px bisa butuh 20+ menit.
Angka yang dilaporkan karena itu adalah latency **pipeline produksi**, bukan
batas kualitas sensor.

Laporan ditulis bertahap setelah setiap foto, jadi hasil tidak hilang bila
proses dihentikan di tengah. Jalankan ulang dengan `--resume` untuk melanjutkan.

Pemakaian:
    .venv\\Scripts\\python.exe scripts/run_gold_ocr.py --resume
    .venv\\Scripts\\python.exe scripts/run_gold_ocr.py --max-side 0   # resolusi asli
"""

from __future__ import annotations

import argparse
import json
import platform
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "src"))
sys.path.insert(0, str(REPO_ROOT / "scripts"))

from _gold_common import CONDITIONS, load_inventory, pick_source  # noqa: E402
from skinmatch_ml.ocr.engine import create_ocr, extract_text  # noqa: E402

KEYWORDS = ("ingredient", "komposisi", "kandungan", "bahan")


def installed_version(name: str) -> str:
    try:
        from importlib.metadata import version

        return version(name)
    except Exception:  # noqa: BLE001
        return "unknown"


def ringkas(records: list[dict]) -> dict:
    per_condition: dict[str, dict] = {}
    for condition in CONDITIONS:
        subset = [r for r in records if r["condition"] == condition]
        if not subset:
            continue
        latency = sorted(r["latency_s"] for r in subset)
        per_condition[condition] = {
            "n": len(subset),
            "latency_median_s": round(latency[len(latency) // 2], 1),
            "latency_min_s": round(latency[0], 1),
            "latency_max_s": round(latency[-1], 1),
            "bars_blok_bahan": sum(1 for r in subset if r["has_keyword"]),
            "baris_median": sorted(r["line_count"] for r in subset)[len(subset) // 2],
            "skor_min_median": round(
                sorted(r["min_score"] for r in subset)[len(subset) // 2], 3
            ),
        }
    return per_condition


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gold-dir", type=Path, default=REPO_ROOT / "eval" / "gold")
    parser.add_argument("--tier", default="small", choices=("tiny", "small", "medium"))
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--only-source", action="store_true")
    parser.add_argument(
        "--max-side",
        type=int,
        default=1280,
        help="perkecil sisi terpanjang ke N px (0 = resolusi asli)",
    )
    args = parser.parse_args()

    inventory = load_inventory(args.gold_dir)
    out_path = args.out or args.gold_dir / "reports" / "ocr_full.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)

    targets: list[tuple[str, dict]] = []
    for product_id, photos in inventory["products"].items():
        if args.only_source:
            targets.append((product_id, pick_source(photos)))
        else:
            targets.extend((product_id, photo) for photo in photos)

    existing: dict[str, dict] = {}
    if args.resume and out_path.exists():
        old = json.loads(out_path.read_text(encoding="utf-8"))
        existing = {r["file"]: r for r in old.get("records", [])}

    pending = [(pid, photo) for pid, photo in targets if photo["file"] not in existing]
    print("=" * 68)
    print("OCR GOLD STANDARD")
    print("=" * 68)
    print(f"Target   : {len(targets)} foto ({'sumber saja' if args.only_source else 'semua'})")
    print(f"Sudah ada: {len(existing)} (resume={args.resume})")
    print(f"Diproses : {len(pending)}")
    print(f"Keluaran : {out_path}")
    print(f"Tier     : {args.tier}\n")

    if pending:
        mulai = time.perf_counter()
        ocr = create_ocr(tier=args.tier)
        print(f"[model siap dalam {time.perf_counter() - mulai:.1f} s]\n", flush=True)

        records = list(existing.values())
        for indeks, (product_id, photo) in enumerate(pending, start=1):
            import cv2

            image = cv2.imread(str(args.gold_dir / "images" / photo["file"]))
            if args.max_side and max(image.shape[:2]) > args.max_side:
                skala = args.max_side / max(image.shape[:2])
                image = cv2.resize(
                    image,
                    None,
                    fx=skala,
                    fy=skala,
                    interpolation=cv2.INTER_AREA,
                )
            tinggi, lebar = image.shape[:2]

            started = time.perf_counter()
            result = ocr.predict(image)
            latency = time.perf_counter() - started

            texts, scores = extract_text(result)
            joined = " ".join(texts)
            record = {
                "product": product_id,
                "file": photo["file"],
                "condition": photo["condition"],
                "input_size": [int(lebar), int(tinggi)],
                "latency_s": round(latency, 1),
                "line_count": len(texts),
                "mean_score": round(sum(scores) / len(scores), 3) if scores else None,
                "min_score": round(min(scores), 3) if scores else None,
                "has_keyword": any(k in joined.lower() for k in KEYWORDS),
                "text": joined,
            }
            records.append(record)
            print(
                f"[{indeks:>2}/{len(pending)}] {photo['file']:<22} "
                f"{latency:6.1f}s  baris={len(texts):>2}  "
                f"bahan={'ya' if record['has_keyword'] else 'TIDAK'}",
                flush=True,
            )

            payload = {
                "environment": {
                    "platform": f"{platform.system()} {platform.release()}",
                    "python": sys.version.split()[0],
                    "paddlepaddle": installed_version("paddlepaddle"),
                    "paddleocr": installed_version("paddleocr"),
                    "tier": args.tier,
                    "textline_orientation": False,
                    "max_side": args.max_side,
                },
                "generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
                "records": records,
                "summary": ringkas(records),
            }
            out_path.write_text(
                json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8"
            )

        records = payload["records"]

    payload = json.loads(out_path.read_text(encoding="utf-8"))
    if not payload.get("summary") and not payload.get("records"):
        print("[KOSONG] belum ada hasil.")
        return 1
    print("\n" + "-" * 68)
    print("RINGKASAN PER KONDISI")
    print("-" * 68)
    print(f"{'kondisi':<14}{'n':>4}{'median s':>10}{'min s':>8}{'max s':>8}{'bahan':>8}")
    for condition, item in payload["summary"].items():
        print(
            f"{condition:<14}{item['n']:>4}{item['latency_median_s']:>10.1f}"
            f"{item['latency_min_s']:>8.1f}{item['latency_max_s']:>8.1f}"
            f"{item['bars_blok_bahan']:>6}/{item['n']}"
        )
    print(f"\nLaporan: {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
