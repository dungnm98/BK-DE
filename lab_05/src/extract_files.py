from pathlib import Path
import pandas as pd


def read_dataset(path: Path) -> pd.DataFrame:
    """Read one CSV or JSON dataset into a DataFrame.

    CSV columns are initially kept as strings so identifiers and phone numbers
    retain leading zeroes. Type conversion belongs to ``normalize``.
    """
    path = Path(path)
    if not path.exists():
        raise FileNotFoundError(f"Dataset file does not exist: {path}")
    if not path.is_file():
        raise ValueError(f"Dataset path is not a file: {path}")

    suffix = path.suffix.lower()
    try:
        if suffix == ".csv":
            return pd.read_csv(path, dtype="string", encoding="utf-8-sig")
        if suffix == ".json":
            return pd.read_json(path, dtype=False, convert_dates=False, encoding="utf-8-sig")
    except (OSError, UnicodeError, ValueError, pd.errors.ParserError, pd.errors.EmptyDataError) as exc:
        raise ValueError(f"Could not read {suffix or 'unknown-format'} dataset {path}: {exc}") from exc

    raise ValueError(f"Unsupported dataset format {suffix!r} for {path}; expected .csv or .json")


def profile(df: pd.DataFrame) -> dict:
    """Return JSON-serializable row, column, missing and duplicate metrics."""
    if not isinstance(df, pd.DataFrame):
        raise TypeError(f"profile() expects a pandas DataFrame, got {type(df).__name__}")

    return {
        "row_count": int(len(df.index)),
        "column_count": int(len(df.columns)),
        "column_names": [str(column) for column in df.columns],
        "missing_by_column": {
            str(column): int(count)
            for column, count in df.isna().sum().items()
        },
        "duplicate_rows": int(df.duplicated().sum()),
    }
