from dataclasses import dataclass
from pathlib import Path
import os
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]
load_dotenv(ROOT / '.env')


@dataclass(frozen=True)
class Settings:
    root: Path = ROOT
    database_url: str | None = os.getenv('DATABASE_URL')
    api_url: str = os.getenv('MOCK_API_URL', 'http://localhost:8000')
    api_key: str | None = os.getenv('MOCK_API_KEY')
    raw_dir: Path = root / 'data' / 'raw'
    reject_dir: Path = root / 'data' / 'reject'
    metadata_dir: Path = root / 'metadata'
    report_dir: Path = root / 'reports'


SETTINGS = Settings()
