"""Profile and normalize the clean Lab 05 file batch; save verification evidence."""
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path

from src.extract_files import profile, read_dataset
from src.logger import get_logger
from src.transform import normalize


LAB_DIR = Path(__file__).resolve().parent
BATCH_DIR = LAB_DIR / "data" / "incremental" / "day_2026-07-01"
EVIDENCE_DIR = LAB_DIR / "evidence"
DATASETS = {
    "customers": "customers_daily.csv",
    "products": "products_daily.csv",
    "orders": "orders_daily.csv",
    "order_items": "order_items_daily.csv",
    "payments": "payments_daily.json",
}


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> Path:
    EVIDENCE_DIR.mkdir(parents=True, exist_ok=True)
    logger = get_logger("lab05.profile", EVIDENCE_DIR / "logs")
    results = {
        "batch_directory": str(BATCH_DIR.relative_to(LAB_DIR)),
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "datasets": {},
    }

    for dataset_name, filename in DATASETS.items():
        path = BATCH_DIR / filename
        try:
            source_hash_before = sha256_file(path)
            raw_df = read_dataset(path)
            raw_snapshot = raw_df.copy(deep=True)
            metrics = profile(raw_df)
            normalized_df = normalize(raw_df)
            source_hash_after = sha256_file(path)

            if not raw_df.equals(raw_snapshot):
                raise AssertionError("normalize() mutated the input DataFrame")
            if raw_df.shape != normalized_df.shape:
                raise AssertionError("normalize() changed the number of rows or columns")
            if source_hash_before != source_hash_after:
                raise AssertionError("normalize() changed the source file")

            metrics.update(
                {
                    "source_file": filename,
                    "source_sha256": source_hash_before,
                    "source_unchanged": True,
                    "normalized_dtypes": {
                        str(column): str(dtype)
                        for column, dtype in normalized_df.dtypes.items()
                    },
                }
            )
            results["datasets"][dataset_name] = metrics
            logger.info(
                "profiled dataset=%s rows=%d columns=%d missing_cells=%d duplicate_rows=%d",
                dataset_name,
                metrics["row_count"],
                metrics["column_count"],
                sum(metrics["missing_by_column"].values()),
                metrics["duplicate_rows"],
            )
        except Exception:
            logger.exception("failed to process dataset=%s file=%s", dataset_name, filename)
            raise

    output_path = EVIDENCE_DIR / "profile_day_2026-07-01.json"
    output_path.write_text(
        json.dumps(results, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    logger.info("saved profiling evidence path=%s", output_path)
    return output_path


if __name__ == "__main__":
    print(main())
