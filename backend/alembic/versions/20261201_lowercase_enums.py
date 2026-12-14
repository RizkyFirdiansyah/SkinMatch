"""standarisasi nilai enum ke lowercase

Menyamakan nilai enum di database dengan `values_callable` pada model:
skin_type, verdict, biological_sex, dan classification_result.

Revision ID: 20261201_lowercase_enums
Revises: 20261128_merge_catalog
Create Date: 2026-12-01 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op

revision: str = "20261201_lowercase_enums"
down_revision: Union[str, Sequence[str], None] = "20261128_merge_catalog"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # users.skin_type: ENUM('Normal', ...) -> ENUM('normal', ...)
    op.execute("ALTER TABLE users MODIFY skin_type VARCHAR(20) NULL")
    op.execute(
        """
        UPDATE users
        SET skin_type = REPLACE(LOWER(skin_type), ' ', '_')
        WHERE skin_type IS NOT NULL
        """
    )
    op.execute(
        "ALTER TABLE users MODIFY skin_type "
        "ENUM('normal','kering','berminyak','sensitif') NULL"
    )

    # users.biological_sex sebelumnya disimpan uppercase.
    op.execute(
        "UPDATE users SET biological_sex = LOWER(biological_sex) "
        "WHERE biological_sex IS NOT NULL"
    )

    # reviews.verdict: ENUM('COCOK','TIDAK_COCOK') -> ENUM('cocok','tidak_cocok')
    op.execute("ALTER TABLE reviews MODIFY verdict VARCHAR(20) NOT NULL")
    op.execute(
        """
        UPDATE reviews
        SET verdict = REPLACE(LOWER(verdict), ' ', '_')
        """
    )
    op.execute(
        "ALTER TABLE reviews MODIFY verdict "
        "ENUM('cocok','tidak_cocok') NOT NULL"
    )

    # classification_result adalah VARCHAR, bukan ENUM, tetapi nilainya juga
    # distandarkan agar konsisten dengan API.
    op.execute(
        """
        UPDATE scans
        SET classification_result = REPLACE(LOWER(classification_result), ' ', '_')
        WHERE classification_result IS NOT NULL
        """
    )


def downgrade() -> None:
    op.execute("ALTER TABLE users MODIFY skin_type VARCHAR(20) NULL")
    op.execute(
        """
        UPDATE users
        SET skin_type = CASE skin_type
            WHEN 'normal' THEN 'Normal'
            WHEN 'kering' THEN 'Kering'
            WHEN 'berminyak' THEN 'Berminyak'
            WHEN 'sensitif' THEN 'Sensitif'
            ELSE NULL
        END
        WHERE skin_type IS NOT NULL
        """
    )
    op.execute(
        "ALTER TABLE users MODIFY skin_type "
        "ENUM('Normal','Kering','Berminyak','Sensitif') NULL"
    )

    op.execute(
        "UPDATE users SET biological_sex = UPPER(biological_sex) "
        "WHERE biological_sex IS NOT NULL"
    )

    op.execute("ALTER TABLE reviews MODIFY verdict VARCHAR(20) NOT NULL")
    op.execute(
        """
        UPDATE reviews
        SET verdict = CASE verdict
            WHEN 'cocok' THEN 'COCOK'
            WHEN 'tidak_cocok' THEN 'TIDAK_COCOK'
            ELSE 'TIDAK_COCOK'
        END
        """
    )
    op.execute(
        "ALTER TABLE reviews MODIFY verdict "
        "ENUM('COCOK','TIDAK_COCOK') NOT NULL"
    )

    op.execute(
        """
        UPDATE scans
        SET classification_result = CASE classification_result
            WHEN 'cocok' THEN 'Cocok'
            WHEN 'tidak_cocok' THEN 'Tidak Cocok'
            ELSE classification_result
        END
        WHERE classification_result IS NOT NULL
        """
    )
