"""merge cabang scan status dan scan product name

Dua cabang migrasi tumbuh dari `20261115_scan_classification_details`:
- `20261124_add_scan_status` (status + error_message) dari branch ini
- `20261127_saved_products` -> `20261127_scan_product_name` dari devel

Revisi ini menyatukan keduanya agar `alembic upgrade head` kembali tunggal.

Revision ID: 20261128_merge_heads
Revises: 20261124_add_scan_status, 20261127_scan_product_name
Create Date: 2026-11-28 00:00:00.000000

"""
from typing import Sequence, Union

revision: str = "20261128_merge_heads"
down_revision: Union[str, Sequence[str], None] = (
    "20261124_add_scan_status",
    "20261127_scan_product_name",
)
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
