"""merge cabang catalog analysis ke mergepoint sebelumnya

`20261124_allow_catalog_analysis_without_image` tumbuh dari
`20261124_scan_review` dan belum pernah disatukan, sehingga `alembic heads`
melaporkan dua kepala. Revisi ini menyatukannya.

Revision ID: 20261128_merge_catalog
Revises: 20261128_merge_heads, 20261124_catalog_analysis
Create Date: 2026-11-28 00:10:00.000000

"""
from typing import Sequence, Union

revision: str = "20261128_merge_catalog"
down_revision: Union[str, Sequence[str], None] = (
    "20261128_merge_heads",
    "20261124_catalog_analysis",
)
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

def upgrade() -> None:
    pass

def downgrade() -> None:
    pass
