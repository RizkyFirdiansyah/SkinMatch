"""Endpoint scan: unggah gambar, jalankan OCR + klasifikasi.

Alur dibuat asinkron: `POST /api/scans` hanya menyimpan gambar dan membuat baris
`Scan` berstatus `processing`, lalu langsung membalas 202. OCR berjalan di
thread terpisah sehingga event loop Uvicorn tidak tersendat dan klien bisa
pindah ke layar hasil tanpa menunggu model selesai bekerja.

Hasil dipantau lewat `GET /api/scans/{scan_id}` yang menyertakan `status`
(`processing` | `ready` | `invalid` | `failed`). Status `invalid` berarti
gambar tidak memuat daftar bahan INCI; baris seperti itu bukan riwayat dan
dibersihkan otomatis.
"""

from __future__ import annotations

import logging
import os
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta

import cv2
import numpy as np
from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    UploadFile,
    status,
)
from sqlalchemy import or_
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_user
from app.database import SessionLocal, get_db
from app.models.product import Product
from app.models.review import Review, VerdictEnum
from app.models.saved_product import SavedProduct
from app.models.scan import Scan
from app.models.user import User
from app.schemas.review import ScanReviewRequest
from app.schemas.scan import ScanListResponse, ScanNameUpdate, ScanResponse
from app.skinmatch_ml import runtime as ml_runtime
from app.skinmatch_ml.classify.model import predict_scores
from app.skinmatch_ml.ocr.engine import extract_text
from app.skinmatch_ml.text.validate import check_ingredient_list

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

# Pemetaan tipe kulit pengguna (lowercase) ke label kelas model ML.
SKIN_TYPE_LABELS = {
    "normal": "Normal",
    "kering": "Kering",
    "sensitif": "Sensitif",
    "berminyak": "Berminyak_Berjerawat",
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

def _scan_image_url(scan: Scan) -> str | None:
    if scan.product and scan.product.image_url:
        return scan.product.image_url
    if scan.image_path:
        return f"/{scan.image_path}"
    return None

# ── Klasifikasi ──────────────────────────────────────────────────────────────

def _classify_ingredients(
    models,
    current_user: User,
    ingredients: list[str],
    *,
    catalog: bool = False,
):
    scores_array = predict_scores(
        models.clf, [", ".join(ingredients)]
    )[0]

    user_label = SKIN_TYPE_LABELS.get(
        str(current_user.skin_type.value).lower(), "Normal"
    )
    labels = models.labels["labels"]

    try:
        user_score = float(scores_array[labels.index(user_label)])
    except (ValueError, IndexError):
        user_score = 0.5

    threshold = models.labels["thresholds"].get(user_label, 0.5)
    is_suitable = user_score >= threshold
    result = "cocok" if is_suitable else "tidak_cocok"
    result_code = 0 if is_suitable else 1
    explanation = (
        f"Produk ini {'cocok' if is_suitable else 'kurang cocok'} untuk kulit "
        f"{current_user.skin_type.value} Anda berdasarkan analisis bahan aktif."
    )
    ingredient_items = [
        {
            "name": ingredient,
            "function": (
                "Nama bahan dari komposisi katalog; model menilai kecocokan "
                "formula secara keseluruhan."
                if catalog
                else "Active / Ingredient"
            ),
            "risk_level": "unknown" if catalog else "safe",
        }
        for ingredient in ingredients
    ]
    ingredients_analysis = (
        {"safe": [], "risky": [], "unknown": ingredient_items}
        if catalog
        else {"safe": ingredient_items, "risky": [], "unknown": []}
    )
    warnings = [] if is_suitable else [
        "Komposisi bahan kurang selaras dengan tipe kulit Anda."
    ]
    if catalog:
        warnings.append(
            "Analisis menggunakan bahan yang dikenali dari data katalog; "
            "hasil ini bukan penilaian keamanan tiap bahan."
        )

    if catalog:
        recommendations = (
            f"Hasil model menunjukkan formula ini cocok dengan kulit "
            f"{current_user.skin_type.value}."
            if is_suitable
            else "Hasil model menunjukkan formula ini kurang cocok dengan "
            f"kulit {current_user.skin_type.value}."
        )
    else:
        recommendations = (
            "Produk ini aman digunakan"
            if is_suitable
            else "Disarankan konsultasi atau pilih produk lain yang lebih sesuai."
        )
    details = {
        "explanation": explanation,
        "ingredients_analysis": ingredients_analysis,
        "warnings": warnings,
        "recommendations": recommendations,
    }
    return {
        "result": result,
        "result_code": result_code,
        "confidence": round(user_score * 100, 1),
        "details": details,
    }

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

    # Tolak sebelum klasifikasi: model yang diberi masukan kosong tetap
    # mengeluarkan verdict, dan verdict itu menyesatkan pengguna.
    check = check_ingredient_list(raw_text, models.matcher, ocr_confidence)
    if not check.ok:
        logger.info(
            "gambar ditolak (%s): %d bahan, cakupan %.2f",
            check.reason,
            check.ingredients,
            check.coverage,
        )
        return {
            "rejected": True,
            "reason": check.reason,
            "message": check.message,
            "raw_text": raw_text,
            "ocr_confidence": ocr_confidence,
            "ocr_seconds": ocr_seconds,
            "classification_details": check.as_details(),
        }

    extracted_ingredients = models.matcher.extract(raw_text)

    started = time.perf_counter()
    scores_array = predict_scores(
        models.clf, [", ".join(extracted_ingredients)]
    )[0]
    classify_seconds = round(time.perf_counter() - started, 3)

    labels = models.labels["labels"]
    user_label = SKIN_TYPE_LABELS.get(str(skin_type_value).lower(), "Normal")

    try:
        user_score = float(scores_array[labels.index(user_label)])
    except (ValueError, IndexError):
        user_score = 0.5

    threshold = models.labels["thresholds"].get(user_label, 0.5)
    is_suitable = user_score >= threshold

    ml_result = "cocok" if is_suitable else "tidak_cocok"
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
    _maybe_purge_invalid_scans()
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

        if result.get("rejected"):
            # Bukan riwayat: baris ini hanya jembatan agar klien yang polling
            # menerima pesan penolakan, lalu dibersihkan oleh `purge_invalid_scans`.
            scan.ocr_raw_text = result["raw_text"]
            scan.ocr_confidence = result["ocr_confidence"]
            scan.status = "invalid"
            scan.error_message = result["message"]
            scan.classification_result = None
            scan.classification_code = None
            scan.confidence = None
            scan.classification_details = result["classification_details"]
            db.commit()
            logger.info(
                "scan %s ditolak tanpa analisis: %s (ocr %.2f dtk)",
                scan_id,
                result["reason"],
                result["ocr_seconds"],
            )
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

# ── Pembersihan scan tanpa bahan ─────────────────────────────────────────────

# Baris `invalid` bukan riwayat; hanya perlu bertahan cukup lama agar klien
# yang polling masih bisa membaca pesan penolakan.
INVALID_SCAN_TTL_HOURS = 24

# Pembersihan tidak perlu dijalankan tiap scan. Satu jam sekali cukup.
PURGE_INTERVAL_SECONDS = 3600

_last_purge = 0.0


def purge_invalid_scans(max_age_hours: int = INVALID_SCAN_TTL_HOURS) -> None:
    """Hapus scan tanpa bahan yang kedaluwarsa beserta file gambarnya."""
    db = SessionLocal()
    try:
        cutoff = datetime.now() - timedelta(hours=max_age_hours)
        stale = (
            db.query(Scan)
            .filter(Scan.status == "invalid", Scan.created_at < cutoff)
            .all()
        )
        if not stale:
            return

        removed = 0
        for scan in stale:
            # Baris yang sudah dipakai ulasan/simpanan tidak boleh dihapus.
            if scan.review is not None:
                continue
            referenced = (
                db.query(SavedProduct.id)
                .filter(SavedProduct.scan_id == scan.id)
                .first()
            )
            if referenced is not None:
                continue

            if scan.image_path:
                try:
                    os.remove(scan.image_path)
                except FileNotFoundError:
                    pass
                except OSError:
                    logger.warning("gagal menghapus gambar scan %s", scan.id)

            db.delete(scan)
            removed += 1

        db.commit()
        if removed:
            logger.info("%d scan tanpa bahan dibersihkan", removed)
    except Exception:  # noqa: BLE001
        logger.warning("gagal membersihkan scan tanpa bahan", exc_info=True)
        db.rollback()
    finally:
        db.close()


def _maybe_purge_invalid_scans() -> None:
    """Jalankan pembersihan paling banyak sekali per `PURGE_INTERVAL_SECONDS`."""
    global _last_purge

    now = time.monotonic()
    if now - _last_purge < PURGE_INTERVAL_SECONDS:
        return

    _last_purge = now
    purge_invalid_scans()

# ── Endpoint ─────────────────────────────────────────────────────────────────

@router.post("", response_model=ScanResponse, status_code=status.HTTP_202_ACCEPTED)
async def create_scan(
    image: UploadFile = File(..., description="Product label image (max 2MB)"),
    product_name: str | None = Form(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Terima gambar, buat baris scan, jalankan analisis di latar belakang."""
    normalized_product_name = " ".join((product_name or "").split()) or None
    if normalized_product_name and len(normalized_product_name) > 150:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Nama produk maksimal 150 karakter.",
        )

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
        product_name=normalized_product_name,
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
            "product_name": new_scan.product_name,
        },
    }

@router.post("/from-product/{product_id}", response_model=ScanResponse, status_code=200)
def analyze_catalog_product(
    product_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not current_user.profile_completed or not current_user.skin_type:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Silakan setup profil kulit Anda terlebih dahulu",
        )

    product = db.query(Product).filter(Product.id == product_id).first()
    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Produk tidak ditemukan",
        )
    if not product.ingredients_text or not product.ingredients_text.strip():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Komposisi produk belum tersedia untuk dianalisis",
        )

    if not ml_runtime.is_ready():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=ml_runtime.unavailable_message(),
        )

    models = ml_runtime.get_models()
    ingredients = models.matcher.extract(product.ingredients_text)
    if not ingredients:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Bahan produk tidak dikenali oleh model analisis",
        )

    classification = _classify_ingredients(
        models,
        current_user,
        ingredients,
        catalog=True,
    )
    details = classification["details"]
    scan = Scan(
        user_id=current_user.id,
        product_id=product.id,
        image_path=None,
        ocr_raw_text=product.ingredients_text,
        ocr_confidence=None,
        classification_result=classification["result"],
        classification_code=classification["result_code"],
        confidence=classification["confidence"],
        classification_details=details,
        status="ready",
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)

    return {
        "status": "success",
        "data": {
            "scan_id": scan.id,
            "user_id": current_user.id,
            "timestamp": scan.created_at.isoformat(),
            "source": "catalog",
            "product_id": product.id,
            "product_name": product.name,
            "brand": product.brand,
            "image_url": product.image_url,
            "ingredients_text": product.ingredients_text,
            "ocr_result": {
                "raw_text": product.ingredients_text,
                "confidence": None,
                "ingredients_detected": len(ingredients),
            },
            "classification": {
                "result": classification["result"],
                "result_code": classification["result_code"],
                "confidence": classification["confidence"],
                **details,
            },
        },
    }

@router.get("", response_model=ScanListResponse)
def get_scans(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Riwayat scan milik pengguna, terbaru lebih dulu.

    Scan yang masih diproses dan scan tanpa daftar bahan disembunyikan:
    keduanya belum/tidak menghasilkan analisis yang layak ditampilkan.
    """
    scans = (
        db.query(Scan)
        .options(joinedload(Scan.review), joinedload(Scan.product))
        .filter(
            Scan.user_id == current_user.id,
            or_(
                Scan.status.is_(None),
                ~Scan.status.in_(["processing", "invalid"]),
            ),
        )
        .order_by(Scan.created_at.desc())
        .all()
    )

    saved_ids = {
        row.scan_id
        for row in db.query(SavedProduct.scan_id).filter(
            SavedProduct.user_id == current_user.id
        ).all()
    }

    return {
        "status": "success",
        "data": {
            "scans": [
                {
                    "scan_id": scan.id,
                    "timestamp": scan.created_at.isoformat(),
                    "product_name": scan.product_name
                    or (scan.product.name if scan.product else None)
                    or f"Hasil pindai #{scan.id}",
                    "brand": scan.product.brand if scan.product else None,
                    "status": scan.status or "ready",
                    "result": scan.classification_result,
                    "confidence": scan.confidence,
                    "has_review": scan.review is not None,
                    "is_saved": scan.id in saved_ids,
                    "thumbnail_url": _scan_image_url(scan),
                    "source": "catalog" if scan.product_id else "scan",
                }
                for scan in scans
            ],
            "pagination": {"total_items": len(scans)},
        },
    }

@router.put("/{scan_id}/review")
def save_scan_review(
    scan_id: int,
    review_data: ScanReviewRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = (
        db.query(Scan)
        .filter(Scan.id == scan_id, Scan.user_id == current_user.id)
        .with_for_update()
        .first()
    )
    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan",
        )

    review = db.query(Review).filter(Review.scan_id == scan.id).first()
    verdict = (
        VerdictEnum.COCOK
        if review_data.verdict == VerdictEnum.COCOK.value
        else VerdictEnum.TIDAK_COCOK
    )
    comment = review_data.comment.strip() if review_data.comment else None
    if review is None:
        review = Review(
            user_id=current_user.id,
            product_id=scan.product_id,
            scan_id=scan.id,
            rating=review_data.rating,
            verdict=verdict,
            comment=comment or None,
        )
        db.add(review)
    else:
        review.rating = review_data.rating
        review.verdict = verdict
        review.comment = comment or None

    db.commit()
    db.refresh(review)

    return {
        "status": "success",
        "data": {
            "scan_id": scan.id,
            "review_id": review.id,
            "rating": review.rating,
            "verdict": review.verdict.value,
            "comment": review.comment,
            "reviewed_at": review.created_at.isoformat(),
        },
    }

@router.delete("/{scan_id}/review")
def delete_scan_review(
    scan_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = (
        db.query(Scan)
        .filter(Scan.id == scan_id, Scan.user_id == current_user.id)
        .with_for_update()
        .first()
    )
    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan",
        )

    review = db.query(Review).filter(Review.scan_id == scan.id).first()
    if review is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Ulasan tidak ditemukan",
        )

    db.delete(review)
    db.commit()
    return {
        "status": "success",
        "data": {
            "scan_id": scan.id,
            "deleted": True,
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
        .options(joinedload(Scan.product))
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
    is_invalid = scan_status == "invalid"

    is_saved = (
        db.query(SavedProduct.id)
        .filter(
            SavedProduct.user_id == current_user.id,
            SavedProduct.scan_id == scan.id,
        )
        .first()
        is not None
    )

    return {
        "status": "success",
        "message": scan.error_message if is_invalid else None,
        "data": {
            "scan_id": scan.id,
            "user_id": scan.user_id,
            "status": scan_status,
            "error": scan.error_message if scan_status == "failed" else None,
            "message": scan.error_message if is_invalid else None,
            "timestamp": scan.created_at.isoformat(),
            "image_url": _scan_image_url(scan),
            "product_name": scan.product_name
            or (scan.product.name if scan.product else None)
            or f"Hasil pindai #{scan.id}",
            "brand": scan.product.brand if scan.product else None,
            "source": "catalog" if scan.product_id else "scan",
            "is_saved": is_saved,
            "ocr_result": {
                "raw_text": scan.ocr_raw_text,
                "confidence": scan.ocr_confidence,
            },
            # Scan tanpa bahan tidak punya hasil klasifikasi; kirim `None`
            # agar klien tidak salah membaca objek berisi nilai kosong.
            "classification": (
                None
                if is_invalid
                else {
                    "result": scan.classification_result,
                    "result_code": scan.classification_code,
                    "confidence": scan.confidence,
                    **classification_details,
                }
            ),
        },
    }

@router.patch("/{scan_id}", response_model=ScanResponse)
def update_scan_product_name(
    scan_id: int,
    payload: ScanNameUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Beri atau ubah nama produk pada scan milik sendiri."""
    scan = db.query(Scan).filter(
        Scan.id == scan_id,
        Scan.user_id == current_user.id,
    ).first()

    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan",
        )

    scan.product_name = payload.product_name
    db.commit()
    db.refresh(scan)

    return {
        "status": "success",
        "message": "Nama produk diperbarui",
        "data": {
            "scan_id": scan.id,
            "product_name": scan.product_name,
        },
    }
