"""allow catalog analyses without an uploaded image

Revision ID: 20261124_catalog_analysis
Revises: 20261124_scan_review
Create Date: 2026-11-24 11:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261124_catalog_analysis"
down_revision: Union[str, Sequence[str], None] = "20261124_scan_review"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.alter_column(
        "scans",
        "image_path",
        existing_type=sa.String(length=255),
        nullable=True,
    )


def downgrade() -> None:
    op.execute("UPDATE scans SET image_path = '' WHERE image_path IS NULL")
    op.alter_column(
        "scans",
        "image_path",
        existing_type=sa.String(length=255),
        nullable=False,
    )
