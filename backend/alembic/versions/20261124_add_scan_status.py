"""tambah status dan error_message pada scans

Analisis scan kini berjalan asinkron: baris dibuat dengan status `processing`
lalu diperbarui menjadi `ready` atau `failed` oleh worker.

Revision ID: 20261124_add_scan_status
Revises: 20261115_scan_classification_details
Create Date: 2026-11-24 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "20261124_add_scan_status"
down_revision: Union[str, Sequence[str], None] = "20261115_scan_classification_details"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "scans",
        sa.Column(
            "status",
            sa.String(length=20),
            nullable=False,
            server_default="ready",
        ),
    )
    op.add_column(
        "scans",
        sa.Column("error_message", sa.Text(), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("scans", "error_message")
    op.drop_column("scans", "status")
