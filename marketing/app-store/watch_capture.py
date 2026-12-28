#!/usr/bin/env python3
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DEVICE = "F84D79D8-0187-469F-AB64-2746C15CCEA0"
BUNDLE = "com.droword.watchkitapp"
SHOTS = Path("/tmp/droword-marketing/watch")


def sim(*args: str) -> str:
    return subprocess.run(["xcrun", "simctl", *args], check=True, capture_output=True, text=True).stdout.strip()


def launch(lang: str) -> None:
    seed = json.loads((ROOT / "seed" / f"{lang}.json").read_text())
    cards = [
        {"id": str(i), "word": e["word"], "translation": e["translation"], "transcription": e.get("transcription")}
        for i, e in enumerate(seed["due"])
    ]
    data = json.dumps(cards, ensure_ascii=False).encode().hex()
    prefs = sim("get_app_container", DEVICE, BUNDLE, "data") + "/Library/Preferences/group.com.droword.shared"
    subprocess.run(["xcrun", "simctl", "terminate", DEVICE, BUNDLE], capture_output=True)
    sim("spawn", DEVICE, "defaults", "write", prefs, "watch.cards", "-data", data)
    sim("spawn", DEVICE, "defaults", "write", prefs, "watch.dueCount", "-int", str(len(cards)))
    sim("launch", DEVICE, BUNDLE, "-AppleLanguages", f"({seed['appleLanguage']})", "-AppleLocale", seed["appleLocale"])
    time.sleep(3)


def shot(lang: str, name: str) -> None:
    folder = SHOTS / lang
    folder.mkdir(parents=True, exist_ok=True)
    sim("io", DEVICE, "screenshot", str(folder / f"{name}.png"))


if __name__ == "__main__":
    command, lang = sys.argv[1], sys.argv[2]
    if command == "launch":
        launch(lang)
        shot(lang, "front")
    else:
        shot(lang, "answer")
    print(SHOTS / lang)
