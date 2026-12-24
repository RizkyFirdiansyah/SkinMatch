from pathlib import Path
from tempfile import TemporaryDirectory

from sqlalchemy import create_engine
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool
from fastapi import HTTPException

from app import paths
from app.api.auth import delete_account
from app.api.scans import delete_scan_history
from app.database import Base
from app.models import Review, SavedProduct, Scan, User
from app.models.review import VerdictEnum
from app.schemas.auth import DeleteAccountRequest
from app.utils.security import hash_password


def _session():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(engine)
    return engine, Session(engine)


def test_delete_scan_history_keeps_saved_and_catalog_scans():
    engine, db = _session()
    previous_scan_dir = paths.SCAN_IMAGE_DIR
    with TemporaryDirectory() as directory:
        paths.SCAN_IMAGE_DIR = Path(directory)
        try:
            user = User(
                name="History User",
                email="history-delete@example.test",
                hashed_password="unused",
            )
            other_user = User(
                name="Other User",
                email="other-history@example.test",
                hashed_password="unused",
            )
            db.add_all([user, other_user])
            db.flush()

            unsaved_image = paths.SCAN_IMAGE_DIR / "unsaved.jpg"
            saved_image = paths.SCAN_IMAGE_DIR / "saved.jpg"
            unsaved_image.write_bytes(b"unsaved")
            saved_image.write_bytes(b"saved")
            unsaved = Scan(
                user_id=user.id,
                image_path=str(unsaved_image),
                status="ready",
                classification_result="cocok",
            )
            saved = Scan(
                user_id=user.id,
                image_path=str(saved_image),
                status="ready",
                classification_result="cocok",
            )
            catalog = Scan(
                user_id=user.id,
                product_id=99,
                status="ready",
                classification_result="cocok",
            )
            other_scan = Scan(
                user_id=other_user.id,
                image_path="other.jpg",
                status="ready",
                classification_result="cocok",
            )
            db.add_all([unsaved, saved, catalog, other_scan])
            db.flush()
            unsaved_id = unsaved.id
            saved_id = saved.id
            catalog_id = catalog.id
            db.add(SavedProduct(user_id=user.id, scan_id=saved.id))
            db.add_all(
                [
                    Review(
                        user_id=user.id,
                        scan_id=unsaved.id,
                        rating=4,
                        verdict=VerdictEnum.COCOK,
                    ),
                    Review(
                        user_id=user.id,
                        scan_id=saved.id,
                        rating=5,
                        verdict=VerdictEnum.COCOK,
                    ),
                ]
            )
            db.commit()

            result = delete_scan_history(current_user=user, db=db)
            db.expire_all()

            remaining_ids = {
                row.id for row in db.query(Scan).filter(Scan.user_id == user.id)
            }
            assert remaining_ids == {saved_id, catalog_id}
            assert db.query(Review).filter(Review.scan_id == unsaved_id).count() == 0
            assert db.query(Review).filter(Review.scan_id == saved_id).count() == 1
            assert unsaved_image.exists() is False
            assert saved_image.exists() is True
            assert result["data"]["deleted_scans"] == 1
            assert result["data"]["retained_saved_scans"] == 1
            assert db.query(Scan).filter(Scan.user_id == other_user.id).count() == 1
        finally:
            paths.SCAN_IMAGE_DIR = previous_scan_dir
            db.close()
            engine.dispose()


def test_delete_account_requires_password_and_removes_all_user_data():
    engine, db = _session()
    previous_scan_dir = paths.SCAN_IMAGE_DIR
    with TemporaryDirectory() as directory:
        paths.SCAN_IMAGE_DIR = Path(directory)
        try:
            user = User(
                name="Account User",
                email="account-delete@example.test",
                hashed_password=hash_password("Correct123!"),
            )
            other_user = User(
                name="Other User",
                email="other-account@example.test",
                hashed_password="unused",
            )
            db.add_all([user, other_user])
            db.flush()

            image = paths.SCAN_IMAGE_DIR / "account-scan.jpg"
            image.write_bytes(b"scan")
            scan = Scan(
                user_id=user.id,
                image_path=str(image),
                status="ready",
                classification_result="cocok",
            )
            other_scan = Scan(
                user_id=other_user.id,
                image_path="other.jpg",
                status="ready",
                classification_result="cocok",
            )
            db.add_all([scan, other_scan])
            db.flush()
            user_id = user.id
            other_user_id = other_user.id
            scan_id = scan.id
            db.add(SavedProduct(user_id=user.id, scan_id=scan.id))
            db.add(
                Review(
                    user_id=user.id,
                    scan_id=scan.id,
                    rating=4,
                    verdict=VerdictEnum.COCOK,
                )
            )
            db.commit()

            try:
                delete_account(
                    request=DeleteAccountRequest(password="Wrong123!"),
                    current_user=user,
                    db=db,
                )
            except HTTPException as error:
                assert error.status_code == 401
            else:
                raise AssertionError("incorrect password must not delete account")
            assert db.query(User).filter(User.id == user.id).count() == 1

            result = delete_account(
                request=DeleteAccountRequest(password="Correct123!"),
                current_user=user,
                db=db,
            )
            db.expire_all()

            assert result["data"]["deleted"] is True
            assert db.query(User).filter(User.id == user_id).count() == 0
            assert db.query(Scan).filter(Scan.user_id == user_id).count() == 0
            assert db.query(Review).filter(Review.user_id == user_id).count() == 0
            assert (
                db.query(SavedProduct)
                .filter(SavedProduct.user_id == user_id)
                .count()
                == 0
            )
            assert image.exists() is False
            assert db.query(Scan).filter(Scan.user_id == other_user_id).count() == 1
        finally:
            paths.SCAN_IMAGE_DIR = previous_scan_dir
            db.close()
            engine.dispose()
