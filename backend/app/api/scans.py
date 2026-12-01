"""Endpoint scan: unggah gambar, jalankan OCR + klasifikasi.

Alur dibuat asinkron: `POST /api/scans` hanya menyimpan gambar dan membuat baris
`Scan` berstatus `processing`, lalu langsung membalas 202. OCR berjalan di
thread terpisah sehingga event loop Uvicorn tidak tersendat dan klien bisa
pindah ke layar hasil tanpa menunggu model selesai bekerja.

Hasil dipantau lewat `GET /api/scans/{scan_id}` yang menyertakan `status`
(`processing` | `ready` | `failed`).
"""

from __future__ import annotations

import logging
import os
import time
import uuid
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.database import SessionLocal, get_db
from app.models.scan import Scan
from app.models.user import User
from app.schemas.scan import ScanListResponse, ScanResponse
from app.skinmatch_ml import runtime as ml_runtime
from app.skinmatch_ml.classify.model import predict_scores
from app.skinmatch_ml.ocr.engine import extract_text

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/scans", tags=["Scans"])

MAX_FILE_SIZE = 2 * 1024 * 1024  # 2MB

ALLOWED_IMAGE_TYPES = {
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp",
}

# Sisi pendek maksimum yang dikirim ke OCR. Teks INCI tetap terbaca pada ukuran
# ini, tetapi jumlah piksel yang diproses turun drastis sehingga deteksi +
# recognisi jauh lebih cepat (foto galeri bisa 4000x3000).
OCR_MAX_SHORT_SIDE = 1080

# Pemetaan tipe kulit pengguna ke label model.
SKIN_TYPE_LABELS = {
    "Normal": "Normal",
    "Kering": "Kering",
    "Sensitif": "Sensitif",
    "Berminyak": "Berminyak_Berjerawat",
}

# Satu worker saja: OCR memakai seluruh inti CPU, menjalankan beberapa sekaligus
# hanya membuat semuanya lebih lambat dan mengunci server.
_executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix="scan-ocr")


# ── Helper gambar ────────────────────────────────────────────────────────────


def _resize_for_ocr(image: np.ndarray) -> np.ndarray:
    """Batasi sisi pendek gambar agar biaya OCR tetap wajar."""
    height, width = image.shape[:2]
    short_side = min(height, width)
    if short_side <= OCR_MAX_SHORT_SIDE:
        return image

    scale = OCR_MAX_SHORT_SIDE / float(short_side)
    return cv2.resize(
        image,
        (max(1, round(width * scale)), max(1, round(height * scale))),
        interpolation=cv2.INTER_AREA,
    )


# ── Pipeline analisis ────────────────────────────────────────────────────────


def _analyze_image(image_path: str, skin_type_value: str) -> dict:
    """Jalankan OCR + lexicon + klasifikasi. Dipanggil dari worker thread."""
    models = ml_runtime.get_models()

    image = cv2.imread(image_path, cv2.IMREAD_COLOR)
    if image is None:
        raise ValueError("gambar tidak dapat dibaca")
    image = _resize_for_ocr(image)

    started = time.perf_counter()
    ocr_output = models.ocr.predict(image)
    ocr_seconds = round(time.perf_counter() - started, 3)

    texts, scores = extract_text(ocr_output)
    raw_text = "\n".join(texts)
    ocr_confidence = float(np.mean(scores) * 100) if scores else 0.0

    extracted_ingredients = models.matcher.extract(raw_text)

    started = time.perf_counter()
    scores_array = predict_scores(
        models.clf, [", ".join(extracted_ingredients)]
    )[0]
    classify_seconds = round(time.perf_counter() - started, 3)

    labels = models.labels["labels"]
    user_label = SKIN_TYPE_LABELS.get(skin_type_value, "Normal")

    try:
        user_score = float(scores_array[labels.index(user_label)])
    except (ValueError, IndexError):
        user_score = 0.5

    threshold = models.labels["thresholds"].get(user_label, 0.5)
    is_suitable = user_score >= threshold

    ml_result = "Cocok" if is_suitable else "Tidak Cocok"
    ml_code = 0 if is_suitable else 1
    confidence = round(user_score * 100, 1)

    explanation = (
        f"Produk ini {'cocok' if is_suitable else 'kurang cocok'} untuk kulit "
        f"{skin_type_value} Anda berdasarkan analisis bahan aktif."
    )

    safe_list = [
        {"name": ing, "function": "Active / Ingredient", "risk_level": "safe"}
        for ing in extracted_ingredients
    ]
    warnings = (
        []
        if is_suitable
        else ["Komposisi bahan kurang selaras dengan tipe kulit Anda."]
    )

    classification_details = {
        "explanation": explanation,
        "ingredients_analysis": {
            "safe": safe_list,
            "risky": [],
            "unknown": [],
        },
        "warnings": warnings,
        "recommendations": (
            "Produk ini aman digunakan"
            if is_suitable
            else "Disarankan konsultasi atau pilih produk lain yang lebih sesuai."
        ),
    }

    return {
        "raw_text": raw_text,
        "ocr_confidence": ocr_confidence,
        "classification_result": ml_result,
        "classification_code": ml_code,
        "confidence": confidence,
        "classification_details": classification_details,
        "ocr_seconds": ocr_seconds,
        "classify_seconds": classify_seconds,
    }


def _run_scan_job(scan_id: int, skin_type_value: str) -> None:
    """Worker: analisis gambar lalu simpan hasilnya ke baris `Scan`."""
    db = SessionLocal()
    started = time.perf_counter()
    try:
        scan = db.get(Scan, scan_id)
        if scan is None:
            logger.warning("scan %s hilang sebelum dianalisis", scan_id)
            return

        try:
            result = _analyze_image(scan.image_path, skin_type_value)
        except Exception as exc:  # noqa: BLE001 - dilaporkan ke klien
            logger.exception("analisis scan %s gagal", scan_id)
            scan.status = "failed"
            scan.error_message = f"{type(exc).__name__}: {exc}"
            db.commit()
            return

        scan.ocr_raw_text = result["raw_text"]
        scan.ocr_confidence = result["ocr_confidence"]
        scan.classification_result = result["classification_result"]
        scan.classification_code = result["classification_code"]
        scan.confidence = result["confidence"]
        scan.classification_details = result["classification_details"]
        scan.status = "ready"
        scan.error_message = None
        db.commit()

        logger.info(
            "scan %s siap dalam %.2f detik (ocr %.2f dtk, klasifikasi %.2f dtk)",
            scan_id,
            time.perf_counter() - started,
            result["ocr_seconds"],
            result["classify_seconds"],
        )
    except Exception:  # noqa: BLE001
        logger.exception("gagal menyimpan hasil scan %s", scan_id)
        db.rollback()
    finally:
        db.close()


def fail_stale_scans() -> None:
    """Tandai scan yang tertinggal `processing` setelah server restart.

    Job berjalan di memori proses, jadi tidak ada yang bisa melanjutkannya
    setelah restart. Tanpa ini, baris tersebut menggantung selamanya dan klien
    akan mem-poll tanpa hasil.
    """
    db = SessionLocal()
    try:
        stale = db.query(Scan).filter(Scan.status == "processing").all()
        if not stale:
            return
        for scan in stale:
            scan.status = "failed"
            scan.error_message = "Server restart saat analisis berjalan."
        db.commit()
        logger.warning(
            "%d scan ditandai gagal karena server restart", len(stale)
        )
    except Exception:  # noqa: BLE001
        logger.warning("gagal menandai scan lama", exc_info=True)
        db.rollback()
    finally:
        db.close()


# ── Endpoint ─────────────────────────────────────────────────────────────────


@router.post("", response_model=ScanResponse, status_code=status.HTTP_202_ACCEPTED)
async def create_scan(
    image: UploadFile = File(..., description="Product label image (max 2MB)"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Terima gambar, buat baris scan, jalankan analisis di latar belakang."""
    contents = await image.read()

    if image.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Format file tidak didukung. Gunakan JPG, PNG, atau WEBP.",
        )

    if len(contents) > MAX_FILE_SIZE:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Ukuran file terlalu besar. Maksimal 2MB.",
        )

    if not current_user.profile_completed or not current_user.skin_type:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Silakan setup profil kulit Anda terlebih dahulu",
        )

    # Tolak lebih awal alih-alih membiarkan klien menunggu sampai timeout.
    if not ml_runtime.is_ready():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=ml_runtime.unavailable_message(),
        )

    # Validasi isi gambar dilakukan worker: decode di sini hanya menambah
    # latensi request tanpa mengubah hasil.
    extension = (
        "jpg"
        if image.content_type in {"image/jpeg", "image/jpg"}
        else image.content_type.split("/")[-1]
    )
    filename = f"{uuid.uuid4()}.{extension}"
    upload_dir = "uploads/scans"
    os.makedirs(upload_dir, exist_ok=True)
    filepath = os.path.join(upload_dir, filename)
    # Simpan sebagai path URL (forward slash) agar konsisten lintas OS
    image_path = f"{upload_dir}/{filename}"

    with open(filepath, "wb") as handle:
        handle.write(contents)

    new_scan = Scan(
        user_id=current_user.id,
        image_path=image_path,
        status="processing",
    )
    db.add(new_scan)
    db.commit()
    db.refresh(new_scan)

    _executor.submit(_run_scan_job, new_scan.id, current_user.skin_type.value)

    return {
        "status": "processing",
        "message": "Gambar diterima. Analisis sedang berjalan.",
        "data": {
            "scan_id": new_scan.id,
            "user_id": current_user.id,
            "status": "processing",
            "timestamp": new_scan.created_at.isoformat(),
            "image_url": f"/{image_path}",
        },
    }


@router.get("", response_model=ScanListResponse)
def get_scans(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Riwayat scan milik pengguna, terbaru lebih dulu.

    Scan yang masih diproses disembunyikan agar riwayat tidak menampilkan
    entri tanpa hasil.
    """
    scans = (
        db.query(Scan)
        .filter(
            Scan.user_id == current_user.id,
            or_(Scan.status.is_(None), Scan.status != "processing"),
        )
        .order_by(Scan.created_at.desc())
        .all()
    )

    return {
        "status": "success",
        "data": {
            "scans": [
                {
                    "scan_id": scan.id,
                    "timestamp": scan.created_at.isoformat(),
                    "product_name": "Unknown Product",  # Future: dari product catalog
                    "brand": None,
                    "status": scan.status or "ready",
                    "result": scan.classification_result,
                    "confidence": scan.confidence,
                    "has_review": False,  # Future: dari review table
                    "thumbnail_url": f"/{scan.image_path}",
                }
                for scan in scans
            ],
            "pagination": {"total_items": len(scans)},
        },
    }


@router.get("/{scan_id}", response_model=ScanResponse)
def get_scan_detail(
    scan_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Detail satu scan. `status` menentukan apakah hasil sudah tersedia."""
    scan = (
        db.query(Scan)
        .filter(Scan.id == scan_id, Scan.user_id == current_user.id)
        .first()
    )

    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan",
        )

    scan_status = scan.status or "ready"
    classification_details = scan.classification_details or {}

    return {
        "status": "success",
        "data": {
            "scan_id": scan.id,
            "user_id": scan.user_id,
            "status": scan_status,
            "error": scan.error_message if scan_status == "failed" else None,
            "timestamp": scan.created_at.isoformat(),
            "image_url": f"/{scan.image_path}",
            "ocr_result": {
                "raw_text": scan.ocr_raw_text,
                "confidence": scan.ocr_confidence,
            },
            "classification": {
                "result": scan.classification_result,
                "result_code": scan.classification_code,
                "confidence": scan.confidence,
                **classification_details,
            },
        },
    }
