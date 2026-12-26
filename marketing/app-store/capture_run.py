#!/usr/bin/env python3
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CATALOG = ROOT.parent.parent / "Droword" / "Localizable.xcstrings"
RUN = Path("/tmp/droword-marketing")


def localized(strings: dict, key: str, lang: str) -> str:
    if lang == "en":
        return key
    unit = strings[key]["localizations"].get(lang, {}).get("stringUnit", {})
    return unit.get("value", key)


def main() -> None:
    lang = sys.argv[1]
    strings = json.loads(CATALOG.read_text())["strings"]
    RUN.mkdir(exist_ok=True)
    run = {
        "seed": str(ROOT / "seed" / f"{lang}.json"),
        "out": str(RUN / "shots" / lang),
        "continueLabel": localized(strings, "Continue", lang),
        "dictionaryLabel": localized(strings, "Dictionary", lang),
    }
    (RUN / "run.json").write_text(json.dumps(run, ensure_ascii=False))
    print(run)


if __name__ == "__main__":
    main()
