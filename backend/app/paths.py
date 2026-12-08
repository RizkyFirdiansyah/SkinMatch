"""Lokasi berkas absolut, dihitung dari modul ini — bukan dari direktori kerja.

Sebelumnya `uploads/`, `models/`, `data/lexicon/`, dan `.env` dibaca relatif
terhadap CWD. Akibatnya `uvicorn` wajib dijalankan dari `backend/`; kalau tidak,
`StaticFiles` melempar `RuntimeError: Directory 'uploads' does not exist` dan
model ML gagal dimuat. Sekarang server bisa dijalankan dari mana pun.
"""

from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
UPLOAD_DIR = BASE_DIR / "uploads"
SCAN_IMAGE_DIR = UPLOAD_DIR / "scans"
PROFILE_IMAGE_DIR = UPLOAD_DIR / "profiles"
PRODUCT_IMAGE_DIR = UPLOAD_DIR / "products"
MODEL_DIR = BASE_DIR / "models"
DATA_DIR = BASE_DIR / "data"
LEXICON_DIR = DATA_DIR / "lexicon"
