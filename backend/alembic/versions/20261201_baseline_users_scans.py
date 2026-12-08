"""baseline users & scans

Revision ID: 20261201_baseline_users_scans
Revises:
Create Date: 2026-12-01 00:00:00.000000

Tabel `users` dan `scans` dulu dibuat manual di database lokal sehingga tidak
pernah punya migration. Akibatnya `alembic upgrade head` di database kosong
gagal di `449c42f0a3c8` (FK `reviews.user_id`/`reviews.scan_id` menunjuk tabel
yang belum ada), dan anggota tim baru tidak bisa menyiapkan DB dari nol.

Migration ini mengisi fondasi itu. Database yang sudah ada tidak terpengaruh:
posisinya sudah di `20261128_merge_catalog`, jadi Alembic tidak menjalankan
revision ini lagi. `449c42f0a3c8` diubah `down_revision`-nya agar rantai tetap
satu head.
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "20261201_baseline_users_scans"
down_revision: Union[str, Sequence[str], None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(length=100), nullable=False),
        sa.Column("email", sa.String(length=100), nullable=False),
        sa.Column("hashed_password", sa.String(length=255), nullable=False),
        # SQLAlchemy Enum menyimpan nama anggota (NORMAL, KERING, ...).
        sa.Column(
            "skin_type",
            sa.Enum("NORMAL", "KERING", "BERMINYAK", "SENSITIF", name="skintypeenum"),
            nullable=True,
        ),
        sa.Column("profile_completed", sa.Boolean(), nullable=True),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=True),
        sa.Column("updated_at", sa.DateTime(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_users_id"), "users", ["id"], unique=False)
    op.create_index(op.f("ix_users_email"), "users", ["email"], unique=True)

    op.create_table(
        "scans",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("image_path", sa.String(length=255), nullable=False),
        sa.Column("ocr_raw_text", sa.Text(), nullable=True),
        sa.Column("ocr_confidence", sa.Float(), nullable=True),
        sa.Column("classification_result", sa.String(length=20), nullable=True),
        sa.Column("classification_code", sa.Integer(), nullable=True),
        sa.Column("confidence", sa.Float(), nullable=True),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=True),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_scans_id"), "scans", ["id"], unique=False)


def downgrade() -> None:
    op.drop_index(op.f("ix_scans_id"), table_name="scans")
    op.drop_table("scans")
    op.drop_index(op.f("ix_users_email"), table_name="users")
    op.drop_index(op.f("ix_users_id"), table_name="users")
    op.drop_table("users")
