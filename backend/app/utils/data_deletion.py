import logging
from collections.abc import Iterable
from pathlib import Path

from app import paths

logger = logging.getLogger(__name__)


def remove_scan_images(image_paths: Iterable[str | None]) -> int:
    """Remove scan uploads without allowing stored paths outside the scan folder."""
    scan_dir = paths.SCAN_IMAGE_DIR.resolve()
    failures = 0

    for image_path in image_paths:
        if not image_path:
            continue

        candidate = Path(image_path)
        if not candidate.is_absolute():
            candidate = paths.BASE_DIR / candidate

        try:
            resolved = candidate.resolve()
        except (OSError, RuntimeError):
            logger.exception("failed to resolve scan image path")
            failures += 1
            continue
        if resolved.parent != scan_dir:
            logger.error("refusing to remove scan image outside scan directory")
            failures += 1
            continue

        try:
            resolved.unlink(missing_ok=True)
        except OSError:
            logger.exception("failed to remove scan image %s", resolved)
            failures += 1

    return failures
