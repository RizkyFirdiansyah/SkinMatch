"""Cek mandiri fitur ulasan scan (tanpa pytest).

Butuh server uji hidup di port 8011:
    .venv/Scripts/python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8011

Jalankan dari `backend/`:
    .venv/Scripts/python.exe tests/check_scan_review.py
"""

import os
import sys
from pathlib import Path

import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.database import SessionLocal
from app.models.review import Review
from app.models.saved_product import SavedProduct
from app.models.scan import Scan
from app.models.user import User

BASE_URL = os.environ.get("SKINMATCH_TEST_URL", "http://127.0.0.1:8011")
PROBE_EMAILS = ("reviewprobe_a@example.com", "reviewprobe_b@example.com")
db = SessionLocal()


def purge_probe_rows() -> int:
    db.rollback()
    users = db.query(User).filter(User.email.in_(PROBE_EMAILS)).all()
    ids = [user.id for user in users]
    if ids:
        db.query(Review).filter(Review.user_id.in_(ids)).delete(synchronize_session=False)
        db.query(SavedProduct).filter(SavedProduct.user_id.in_(ids)).delete(
            synchronize_session=False
        )
        db.query(Scan).filter(Scan.user_id.in_(ids)).delete(synchronize_session=False)
        db.query(User).filter(User.id.in_(ids)).delete(synchronize_session=False)
        db.commit()
    return len(ids)


def call(method: str, path: str, headers=None, json=None):
    return requests.request(method, BASE_URL + path, headers=headers, json=json, timeout=60)


def check(label: str, condition: bool, detail: object = "") -> None:
    if not condition:
        raise AssertionError(f"GAGAL: {label} {detail}".strip())
    print(f"  ok  {label}")


def register(email: str) -> tuple[int, dict]:
    response = call(
        "POST",
        "/api/auth/register",
        json={
            "name": "Review Probe",
            "email": email,
            "password": "Test12345!",
            "confirm_password": "Test12345!",
        },
    )
    assert response.status_code in (200, 201), response.text
    token = response.json()["data"]["token"]
    db.rollback()  # MySQL REPEATABLE READ: snapshot baru agar baris commit API terlihat
    user = db.query(User).filter(User.email == email).first()
    assert user is not None, f"user {email} tidak ketemu setelah register"
    return user.id, {"Authorization": f"Bearer {token}"}


def make_scan(user_id: int, tag: str) -> int:
    scan = Scan(
        user_id=user_id,
        image_path=f"uploads/probe_{tag}.png",
        classification_result="Cocok",
        classification_code=1,
        confidence=87.5,
        classification_details={"explanation": "probe"},
        status="ready",
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)
    return scan.id


try:
    stale = purge_probe_rows()
    if stale:
        print(f"purge: {stale} user probe sisa run sebelumnya dihapus")
    user_a, headers_a = register(PROBE_EMAILS[0])
    user_b, headers_b = register(PROBE_EMAILS[1])
    scan_a = make_scan(user_a, "review_a")
    scan_b = make_scan(user_b, "review_b")
    print(f"user A={user_a} scan={scan_a} | user B={user_b} scan={scan_b}")

    print("\n[1] tulis ulasan pertama")
    body = call(
        "PUT",
        f"/api/scans/{scan_a}/review",
        headers=headers_a,
        json={"rating": 5, "verdict": "Cocok", "comment": "  mantap  "},
    ).json()
    check("rating tersimpan", body["data"]["rating"] == 5, body["data"])
    check("verdict tersimpan", body["data"]["verdict"] == "Cocok", body["data"])
    check("komentar dirapikan", body["data"]["comment"] == "mantap", body["data"])
    review_id = body["data"]["review_id"]

    body = call("GET", "/api/scans", headers=headers_a).json()
    row = next(r for r in body["data"]["scans"] if r["scan_id"] == scan_a)
    check("riwayat menandai has_review", row["has_review"] is True, row)

    print("\n[2] ulasan kedua menimpa, bukan menggandakan")
    body = call(
        "PUT",
        f"/api/scans/{scan_a}/review",
        headers=headers_a,
        json={"rating": 2, "verdict": "Tidak Cocok", "comment": ""},
    ).json()
    check("review_id sama", body["data"]["review_id"] == review_id, body["data"])
    check("rating berubah", body["data"]["rating"] == 2, body["data"])
    check("verdict berubah", body["data"]["verdict"] == "Tidak Cocok", body["data"])
    check("komentar kosong jadi null", body["data"]["comment"] is None, body["data"])
    db.rollback()
    count = db.query(Review).filter(Review.scan_id == scan_a).count()
    check("tetap satu baris di DB", count == 1, count)

    print("\n[3] validasi input")
    for label, payload in (
        ("rating 0", {"rating": 0, "verdict": "Cocok"}),
        ("rating 6", {"rating": 6, "verdict": "Cocok"}),
        ("verdict salah", {"rating": 3, "verdict": "cocok"}),
        ("komentar 501 char", {"rating": 3, "verdict": "Cocok", "comment": "x" * 501}),
        ("field hilang", {}),
    ):
        response = call("PUT", f"/api/scans/{scan_a}/review", headers=headers_a, json=payload)
        check(f"{label} -> 422", response.status_code == 422, response.status_code)

    response = call(
        "PUT",
        f"/api/scans/{scan_a}/review",
        headers=headers_a,
        json={"rating": 3, "verdict": "Cocok", "comment": "x" * 500},
    )
    check("komentar 500 char diterima", response.status_code == 200, response.status_code)

    print("\n[4] isolasi antar user")
    response = call(
        "PUT",
        f"/api/scans/{scan_b}/review",
        headers=headers_a,
        json={"rating": 1, "verdict": "Tidak Cocok"},
    )
    check("scan user lain -> 404", response.status_code == 404, response.status_code)
    body = call("GET", "/api/scans", headers=headers_b).json()
    row = next(r for r in body["data"]["scans"] if r["scan_id"] == scan_b)
    check("scan B tetap tanpa ulasan", row["has_review"] is False, row)

    print("\n[5] hapus ulasan")
    body = call("DELETE", f"/api/scans/{scan_a}/review", headers=headers_a).json()
    check("hapus sukses", body["data"]["deleted"] is True, body["data"])
    body = call("GET", "/api/scans", headers=headers_a).json()
    row = next(r for r in body["data"]["scans"] if r["scan_id"] == scan_a)
    check("has_review kembali false", row["has_review"] is False, row)
    response = call("DELETE", f"/api/scans/{scan_a}/review", headers=headers_a)
    check("hapus kedua -> 404", response.status_code == 404, response.status_code)

    print("\n[6] auth wajib")
    response = call(
        "PUT",
        f"/api/scans/{scan_a}/review",
        json={"rating": 4, "verdict": "Cocok"},
    )
    check("tanpa token -> 403/401", response.status_code in (401, 403), response.status_code)

    print("\nSEMUA CEK LULUS")
finally:
    removed = purge_probe_rows()
    print(f"cleanup: {removed} user probe dihapus")
    db.close()
