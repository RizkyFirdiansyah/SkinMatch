from datetime import datetime

from sqlalchemy import create_engine
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

from app.api.scans import get_scans
from app.database import Base
from app.models import Category, Product, Review, SavedProduct, Scan, User  # noqa: F401


def test_scan_history_excludes_failed_scans_without_a_verdict():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(engine)

    with Session(engine) as db:
        user = User(name="Test User", email="history@example.test", hashed_password="x")
        db.add(user)
        db.flush()

        ready_scan = Scan(
            user_id=user.id,
            image_path="ready.jpg",
            status="ready",
            classification_result="cocok",
            created_at=datetime(2026, 12, 14, 11, 5),
        )
        failed_scan = Scan(
            user_id=user.id,
            image_path="failed.jpg",
            status="failed",
            classification_result=None,
            created_at=datetime(2026, 12, 14, 10, 44),
        )
        db.add_all([ready_scan, failed_scan])
        db.flush()

        response = get_scans(current_user=user, db=db)

        assert [row["scan_id"] for row in response["data"]["scans"]] == [
            ready_scan.id
        ]
        assert response["data"]["pagination"]["total_items"] == 1
