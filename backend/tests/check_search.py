"""Cek mandiri pencarian, filter, dan urutan katalog produk (tanpa pytest).

Jalankan dari folder `backend/`:

    .venv/Scripts/python.exe tests/check_search.py
"""

from __future__ import annotations

import sys
from pathlib import Path

from sqlalchemy import create_engine
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

from app.api.search import search_products  # noqa: E402
from app.database import Base  # noqa: E402
from app.models import Category, Product  # noqa: E402
from app.import_products import price_from_description  # noqa: E402

failures: list[str] = []


def check(condition: bool, message: str) -> None:
    if not condition:
        failures.append(message)


def run_search(db: Session, **overrides):
    defaults = {
        "brand": None,
        "category": None,
        "keyword": None,
        "search_in": "all",
        "categories": None,
        "brands": None,
        "min_price": None,
        "max_price": None,
        "include_ingredients": None,
        "exclude_ingredients": None,
        "sort_by": "name",
        "limit": 10,
        "offset": 0,
    }
    defaults.update(overrides)
    return search_products(db=db, **defaults)["data"]


def main() -> int:
    check(
        price_from_description("Kisaran harga marketplace: Rp 113.000-Rp 123.000")
        == 118000,
        "harga tengah dari deskripsi rentang",
    )
    check(
        price_from_description("Kisaran harga: Rp 50.000") == 50000,
        "harga tunggal dari deskripsi",
    )
    check(price_from_description("Tanpa harga") is None, "deskripsi tanpa harga")

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(engine)
    with Session(engine) as db:
        serum = Category(name="Serum", slug="serum")
        toner = Category(name="Toner", slug="toner")
        db.add_all([serum, toner])
        db.flush()
        db.add_all(
            [
                Product(
                    name="Alpha Serum",
                    brand="Beta",
                    category_id=serum.id,
                    price=100000,
                    ingredients_text="Aqua, Niacinamide",
                ),
                Product(
                    name="Beta Toner",
                    brand="Alpha",
                    category_id=toner.id,
                    price=50000,
                    ingredients_text="Aqua, Glycerin",
                ),
                Product(
                    name="Gamma Cream",
                    brand="Gamma",
                    category_id=serum.id,
                    price=None,
                    ingredients_text="",
                ),
            ]
        )
        db.commit()

        data = run_search(db)
        check(data["pagination"]["total"] == 3, "semua produk ditemukan")
        alpha = next(p for p in data["products"] if p["name"] == "Alpha Serum")
        check(
            alpha["ingredients"] == ["Aqua", "Niacinamide"],
            "daftar produk mengembalikan ingredients",
        )

        data = run_search(db, keyword="alpha", search_in="name")
        check(
            [p["name"] for p in data["products"]] == ["Alpha Serum"],
            "cari berdasarkan nama",
        )
        data = run_search(db, keyword="alpha", search_in="brand")
        check(
            [p["name"] for p in data["products"]] == ["Beta Toner"],
            "cari berdasarkan merek",
        )
        data = run_search(db, keyword="niacinamide", search_in="ingredient")
        check(
            [p["name"] for p in data["products"]] == ["Alpha Serum"],
            "cari berdasarkan bahan",
        )
        data = run_search(db, keyword="alpha", search_in="all")
        check(data["pagination"]["total"] == 2, "cari di semua kolom")

        data = run_search(db, categories="serum", brands="Beta")
        check(
            [p["name"] for p in data["products"]] == ["Alpha Serum"],
            "filter kategori dan merek",
        )
        data = run_search(db, include_ingredients="Niacinamide")
        check(
            [p["name"] for p in data["products"]] == ["Alpha Serum"],
            "filter mengandung bahan",
        )
        data = run_search(db, exclude_ingredients="Glycerin")
        check(
            sorted(p["name"] for p in data["products"])
            == ["Alpha Serum", "Gamma Cream"],
            "filter tanpa bahan tetap menyertakan produk tanpa data bahan",
        )
        data = run_search(db, min_price=40000, max_price=60000)
        check(
            [p["name"] for p in data["products"]] == ["Beta Toner"],
            "filter rentang harga",
        )

        data = run_search(db, sort_by="price_asc")
        check(
            [p["name"] for p in data["products"]]
            == ["Beta Toner", "Alpha Serum", "Gamma Cream"],
            "urutan harga terendah menaruh produk tanpa harga di akhir",
        )
        data = run_search(db, sort_by="price_desc")
        check(
            [p["name"] for p in data["products"]]
            == ["Alpha Serum", "Beta Toner", "Gamma Cream"],
            "urutan harga tertinggi menaruh produk tanpa harga di akhir",
        )

    if failures:
        for failure in failures:
            print(f"GAGAL: {failure}")
        return 1
    print("Semua cek pencarian produk lulus.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
