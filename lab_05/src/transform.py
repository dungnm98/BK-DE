import re
import pandas as pd


NUMERIC_COLUMNS = {
    "amount",
    "cost_price",
    "discount_amount",
    "order_total",
    "quantity",
    "unit_price",
}
DATETIME_SUFFIXES = ("_at", "_date", "_datetime", "_timestamp")
ENUM_COLUMNS = {"channel", "customer_segment", "payment_method", "payment_status", "status"}


def _normalize_column_name(name: object) -> str:
    value = re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", str(name).strip())
    value = re.sub(r"[^A-Za-z0-9]+", "_", value)
    value = re.sub(r"_+", "_", value).strip("_").lower()
    if not value:
        raise ValueError(f"Column name {name!r} becomes empty after normalization")
    return value


def normalize(df: pd.DataFrame) -> pd.DataFrame:
    """Return a normalized copy without mutating the input DataFrame.

    Invalid numeric or datetime values raise ``ValueError`` instead of being
    silently converted to missing values or dropped.
    """
    if not isinstance(df, pd.DataFrame):
        raise TypeError(f"normalize() expects a pandas DataFrame, got {type(df).__name__}")

    result = df.copy(deep=True)
    result.columns = [_normalize_column_name(column) for column in result.columns]
    duplicated_columns = result.columns[result.columns.duplicated()].tolist()
    if duplicated_columns:
        raise ValueError(f"Column names collide after normalization: {duplicated_columns}")

    for column in result.columns:
        series = result[column]

        # Normalize text without turning nulls into literal strings.
        if column == "email" or column in ENUM_COLUMNS:
            series = series.astype("string").str.strip()
            series = series.mask(series.eq(""), pd.NA)
        elif (
            pd.api.types.is_object_dtype(series.dtype)
            or pd.api.types.is_string_dtype(series.dtype)
        ):
            series = series.astype("string").str.strip()
            series = series.mask(series.eq(""), pd.NA)

        if column == "email":
            series = series.str.lower()
        elif column in ENUM_COLUMNS:
            series = series.str.lower()

        if column in NUMERIC_COLUMNS:
            try:
                numeric = pd.to_numeric(series, errors="raise")
            except (TypeError, ValueError) as exc:
                raise ValueError(f"Column {column!r} contains a non-numeric value: {exc}") from exc
            if column == "quantity":
                non_null = numeric.dropna()
                if ((non_null % 1) != 0).any():
                    raise ValueError("Column 'quantity' contains a non-integer value")
                result[column] = numeric.astype("Int64")
            else:
                result[column] = numeric.astype("Float64")
            continue

        if any(column.endswith(suffix) for suffix in DATETIME_SUFFIXES):
            try:
                result[column] = pd.to_datetime(series, errors="raise", utc=True, format="mixed")
            except (TypeError, ValueError) as exc:
                raise ValueError(f"Column {column!r} contains an invalid datetime: {exc}") from exc
            continue

        result[column] = series

    return result
