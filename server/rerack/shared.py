"""The data files the app and the server both read."""

import json
from pathlib import Path

_DATA = Path(__file__).resolve().parents[2] / "data"

ENUMS = json.loads((_DATA / "enums.json").read_text(encoding="utf-8"))
CONFIG = json.loads((_DATA / "config.json").read_text(encoding="utf-8"))
