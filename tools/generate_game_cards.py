#!/usr/bin/env python3
"""Generate landscape game-card illustrations from the gameplay screenshots.

Each 540x960 preview in assets/screenshots is cropped to the playfield
landscape (matching the two-column tile aspect), resized to 512x314 and masked
with rounded corners for the home hub tiles.
Run from the repo root: python3 tools/generate_game_cards.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SCREENSHOTS = ROOT / "assets" / "screenshots"
OUT_DIR = ROOT / "assets" / "game_cards"

GAMES = (
    "bakery",
    "cafeteria",
    "carpentry",
    "carwash",
    "farm",
    "gasstation",
    "hotel",
    "laundry",
    "lumber",
    "pizzeria",
    "supermarket",
)

# Screenshot playfield area shared by every game preview (540x960 frames).
CROP_BOX = (30, 260, 510, 554)
CARD_SIZE = (512, 314)
CORNER_RADIUS = 40


def build_card(game_id: str) -> None:
    source = SCREENSHOTS / f"{game_id}.png"
    image = Image.open(source).convert("RGBA")
    card = image.crop(CROP_BOX).resize(CARD_SIZE, Image.LANCZOS)

    mask = Image.new("L", CARD_SIZE, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle(
        (0, 0, CARD_SIZE[0] - 1, CARD_SIZE[1] - 1),
        radius=CORNER_RADIUS,
        fill=255,
    )
    card.putalpha(mask)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    card.save(OUT_DIR / f"{game_id}.png")


def main() -> None:
    for game_id in GAMES:
        build_card(game_id)
        print(f"wrote {OUT_DIR / f'{game_id}.png'}")


if __name__ == "__main__":
    main()
