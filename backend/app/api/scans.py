from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    UploadFile,
    status,
)
from sqlalchemy.orm import Session, joinedload
from app.database import get_db
from app.api.deps import get_current_user
from app.models.user import User
from app.models.product import Product
from app.models.review import Review, VerdictEnum
from app.models.scan import Scan
from app.models.saved_product import SavedProduct
from app.schemas.review import ScanReviewRequest
from app.schemas.scan import ScanResponse, ScanListResponse, ScanNameUpdate
import os
import uuid
import joblib
import json
import numpy as np
import cv2
import threading
from pathlib import Path
from app.skinmatch_ml.ocr.engine import create_ocr, extract_text
from app.skinmatch_ml.text.extract import LexiconMatcher
from app.skinmatch_ml.text.ingredient_safety import (
    analyze_ingredients,
    build_warnings,
    load_rules,
)
from app.skinmatch_ml.classify.model import predict_scores

router = APIRouter(prefix="/api/scans", tags=["Scans"])

# Global ML State
_ml_state = {
    "ocr": None,
    "matcher": None,
    "clf": None,
    "labels_config": None,
    "ingredient_rules": None,
    "initialized": False
}
_lock = threading.Lock()

def _ensure_classifier_initialized():
    with _lock:
        if _ml_state["classifier_initialized"]:
            return

        # Load Lexicon
        lex_path = Path("data/lexicon/lexicon_v1.csv")
        alias_path = Path("data/lexicon/alias_v1.csv")
        _ml_state["matcher"] = LexiconMatcher.from_files(lex_path, alias_path)
        
        # Map skinmatch_ml to app.skinmatch_ml for joblib unpickling compatibility
        import sys
        import app.skinmatch_ml
        import app.skinmatch_ml.classify
        import app.skinmatch_ml.classify.model
        import app.skinmatch_ml.text
        import app.skinmatch_ml.ocr
        
        sys.modules['skinmatch_ml'] = app.skinmatch_ml
        sys.modules['skinmatch_ml.classify'] = app.skinmatch_ml.classify
        sys.modules['skinmatch_ml.classify.model'] = app.skinmatch_ml.classify.model
        sys.modules['skinmatch_ml.text'] = app.skinmatch_ml.text
        sys.modules['skinmatch_ml.ocr'] = app.skinmatch_ml.ocr

        # Load Model
        _ml_state["clf"] = joblib.load("models/model.joblib")
        with open("models/labels.json", "r", encoding="utf-8") as f:
            _ml_state["labels_config"] = json.load(f)

        # Load tabel aturan keamanan per bahan
        _ml_state["ingredient_rules"] = load_rules("data/ingredient_rules.json")

        _ml_state["initialized"] = True


def _classify_ingredients(current_user: User, ingredients: list[str], *, catalog: bool = False):
    text_for_clf = ", ".join(ingredients)
    scores_array = predict_scores(_ml_state["clf"], [text_for_clf])[0]

    skin_type_map = {
        "Normal": "Normal",
        "Kering": "Kering",
        "Sensitif": "Sensitif",
        "Berminyak": "Berminyak_Berjerawat"
    }
    user_label = skin_type_map.get(current_user.skin_type.value, "Normal")
    labels = _ml_state["labels_config"]["labels"]

    try:
        label_idx = labels.index(user_label)
        user_score = float(scores_array[label_idx])
    except (ValueError, IndexError):
        user_score = 0.5

    threshold = _ml_state["labels_config"]["thresholds"].get(user_label, 0.5)
    is_suitable = user_score >= threshold
    result = "Cocok" if is_suitable else "Tidak Cocok"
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
            else f"Hasil model menunjukkan formula ini kurang cocok dengan "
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


def _scan_image_url(scan: Scan) -> str | None:
    if scan.product and scan.product.image_url:
        return scan.product.image_url
    if scan.image_path:
        return f"/{scan.image_path}"
    return None


MAX_FILE_SIZE = 2 * 1024 * 1024  # 2MB

# Allowed image types
ALLOWED_IMAGE_TYPES = {
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp"
}

@router.post("", response_model=ScanResponse, status_code=200)
async def create_scan(
    image: UploadFile = File(..., description="Product label image (max 2MB)"),
    product_name: str | None = Form(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Upload & analyze product image
    
    Flow:
    1. Validate file size
    2. Save image
    3. OCR extraction (DUMMY for now - will integrate Risky's module)
    4. ML classification (DUMMY for now - will integrate Rizky's model)
    5. Save to database
    6. Return result
    """
    
    normalized_product_name = " ".join((product_name or "").split()) or None
    if normalized_product_name and len(normalized_product_name) > 150:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Nama produk maksimal 150 karakter.",
        )

    # 1. Validate file size (max 2MB)
    contents = await image.read()
    file_size = len(contents)
    
    # Validate file type
    if image.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Format file tidak didukung. Gunakan JPG, PNG, atau WEBP."
        )
    
    if file_size > MAX_FILE_SIZE:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Ukuran file terlalu besar. Maksimal 2MB."
        )

    # Check if profile completed
    if not current_user.profile_completed or not current_user.skin_type:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Silakan setup profil kulit Anda terlebih dahulu"
        )

    # 2. Save image to disk
    extension = "jpg" if image.content_type in {"image/jpeg", "image/jpg"} else image.content_type.split("/")[-1]
    filename = f"{uuid.uuid4()}.{extension}"
    upload_dir = "uploads/scans"
    os.makedirs(upload_dir, exist_ok=True)
    filepath = os.path.join(upload_dir, filename)
    # Simpan sebagai path URL (forward slash) agar konsisten lintas OS
    image_path = f"{upload_dir}/{filename}"
    
    with open(filepath, "wb") as f:
        f.write(contents)
    
    # 3. Real OCR & Lexicon Extraction
    _ensure_initialized()
    
    img = cv2.imdecode(np.frombuffer(contents, np.uint8), cv2.IMREAD_COLOR)
    if img is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Gambar tidak dapat dibaca"
        )
    
    try:
        ocr_output = _ml_state["ocr"].predict(img)
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"OCR gagal: {type(exc).__name__}"
        ) from exc
        
    texts, scores = extract_text(ocr_output)
    raw_text = "\n".join(texts)
    ocr_confidence = float(np.mean(scores) * 100) if scores else 0.0
    
    # Extract ingredients using LexiconMatcher
    extracted_ingredients = _ml_state["matcher"].extract(raw_text)
    
    # 4. ML Classification using model.joblib
    text_for_clf = ", ".join(extracted_ingredients)
    scores_array = predict_scores(_ml_state["clf"], [text_for_clf])[0]
    
    skin_type_map = {
        "Normal": "Normal",
        "Kering": "Kering",
        "Sensitif": "Sensitif",
        "Berminyak": "Berminyak_Berjerawat"
    }
    user_label = skin_type_map.get(current_user.skin_type.value, "Normal")
    labels = _ml_state["labels_config"]["labels"]
    
    try:
        label_idx = labels.index(user_label)
        user_score = float(scores_array[label_idx])
    except (ValueError, IndexError):
        user_score = 0.5
        
    threshold = _ml_state["labels_config"]["thresholds"].get(user_label, 0.5)
    is_suitable = user_score >= threshold
    
    ml_result = "Cocok" if is_suitable else "Tidak Cocok"
    ml_code = 0 if is_suitable else 1
    confidence = round(user_score * 100, 1)
    
    explanation = f"Produk ini {'cocok' if is_suitable else 'kurang cocok'} untuk kulit {current_user.skin_type.value} Anda berdasarkan analisis bahan aktif."
    
    ingredients_analysis = analyze_ingredients(
        extracted_ingredients,
        current_user.skin_type.value,
        _ml_state["ingredient_rules"],
    )
    warnings = [] if is_suitable else ["Komposisi bahan kurang selaras dengan tipe kulit Anda."]
    warnings += build_warnings(ingredients_analysis["risky"])

    risky_names = [item["name"] for item in ingredients_analysis["risky"]]
    if is_suitable and risky_names:
        recommendations = (
            "Produk ini cocok untuk tipe kulit Anda, tetapi ada bahan yang perlu "
            f"diperhatikan ({', '.join(risky_names[:3])}). Uji dulu di area kecil."
        )
    elif is_suitable:
        recommendations = "Produk ini aman digunakan"
    else:
        recommendations = "Disarankan konsultasi atau pilih produk lain yang lebih sesuai."

    classification_details = {
        "explanation": explanation,
        "ingredients_analysis": ingredients_analysis,
        "warnings": warnings,
        "recommendations": recommendations
    }

    # 5. Save to database
    new_scan = Scan(
        user_id=current_user.id,
        image_path=image_path,
        ocr_raw_text=raw_text,
        ocr_confidence=ocr_confidence,
        classification_result=ml_result,
        classification_code=ml_code,
        confidence=confidence,
        classification_details=classification_details,
        product_name=normalized_product_name,
    )
    
    db.add(new_scan)
    db.commit()
    db.refresh(new_scan)
    
    # 6. Return result
    return {
        "status": "success",
        "data": {
            "scan_id": new_scan.id,
            "user_id": current_user.id,
            "timestamp": new_scan.created_at.isoformat(),
            "image_url": f"/{image_path}",
            "product_name": new_scan.product_name,
            "ocr_result": {
                "raw_text": raw_text,
                "confidence": ocr_confidence,
                "ingredients_detected": len(extracted_ingredients)
            },
            "classification": {
                "result": ml_result,
                "result_code": ml_code,
                "confidence": confidence,
                "explanation": explanation,
                "ingredients_analysis": ingredients_analysis,
                "warnings": warnings,
                "recommendations": classification_details["recommendations"]
            }
        }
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

    _ensure_classifier_initialized()
    ingredients = _ml_state["matcher"].extract(product.ingredients_text)
    if not ingredients:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Bahan produk tidak dikenali oleh model analisis",
        )

    classification = _classify_ingredients(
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
    db: Session = Depends(get_db)
):
    """
    Get scan history for current user
    - Sorted by newest first
    """
    
    scans = (
        db.query(Scan)
        .options(joinedload(Scan.review), joinedload(Scan.product))
        .filter(Scan.user_id == current_user.id)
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
                    "result": scan.classification_result,
                    "confidence": scan.confidence,
                    "has_review": False,  # Future: check dari review table
                    "is_saved": scan.id in saved_ids,
                    "thumbnail_url": (
                        scan.product.image_url
                        if scan.product and scan.product.image_url
                        else f"/{scan.image_path}"
                        if scan.image_path
                        else None
                    ),
                    "source": "catalog" if scan.product_id else "scan",
                }
                for scan in scans
            ],
            "pagination": {
                "total_items": len(scans)
            }
        }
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
    db: Session = Depends(get_db)
):
    """
    Get scan detail by ID
    - Only accessible by owner
    """
    
    scan = (
        db.query(Scan)
        .options(joinedload(Scan.product))
        .filter(Scan.id == scan_id, Scan.user_id == current_user.id)
        .first()
    )
    
    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan"
        )

    classification_details = scan.classification_details or {}

    is_saved = (
        db.query(SavedProduct.id)
        .filter(SavedProduct.user_id == current_user.id, SavedProduct.scan_id == scan.id)
        .first()
        is not None
    )

    return {
        "status": "success",
        "data": {
            "scan_id": scan.id,
            "user_id": scan.user_id,
            "timestamp": scan.created_at.isoformat(),
            "image_url": (
                scan.product.image_url
                if scan.product and scan.product.image_url
                else f"/{scan.image_path}"
                if scan.image_path
                else None
            ),
            "product_name": scan.product_name
            or (scan.product.name if scan.product else None)
            or f"Hasil pindai #{scan.id}",
            "brand": scan.product.brand if scan.product else None,
            "source": "catalog" if scan.product_id else "scan",
            "is_saved": is_saved,
            "ocr_result": {
                "raw_text": scan.ocr_raw_text,
                "confidence": scan.ocr_confidence
            },
            "classification": {
                "result": scan.classification_result,
                "result_code": scan.classification_code,
                "confidence": scan.confidence,
                **classification_details
            }
        }
    }

@router.patch("/{scan_id}", response_model=ScanResponse)
def update_scan_product_name(
    scan_id: int,
    payload: ScanNameUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Beri atau ubah nama produk pada scan milik sendiri
    - Nama bebas, boleh sama antar scan
    """
    scan = db.query(Scan).filter(
        Scan.id == scan_id,
        Scan.user_id == current_user.id
    ).first()

    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan tidak ditemukan"
        )

    scan.product_name = payload.product_name
    db.commit()
    db.refresh(scan)

    return {
        "status": "success",
        "message": "Nama produk diperbarui",
        "data": {
            "scan_id": scan.id,
            "product_name": scan.product_name
        }
    }