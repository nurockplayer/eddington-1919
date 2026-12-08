"""Generate the shared Act IV/V display negative from the plate fixture."""

import json
from pathlib import Path

import numpy as np
from PIL import Image


ASSETS = Path(__file__).resolve().parent
FIXTURE = ASSETS.parents[3] / "slice3d/assets/plates/principe_oxford.json"
SIZE = 1536


def smoothstep(start, end, value):
    t = np.clip((value - start) / (end - start), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def plume(angle, direction, width):
    offset = (angle - direction + np.pi) % (2.0 * np.pi) - np.pi
    return np.exp(-0.5 * np.square(offset / width))


def build():
    plate = json.loads(FIXTURE.read_text())
    calibration = plate["calibration"]
    scale = SIZE / calibration["plate_span_px"]
    coords = np.arange(SIZE, dtype=np.float32) + 0.5
    center_x, center_y = calibration["solar_center_px"]
    x = (coords[None, :] / scale - center_x) / calibration["solar_radius_px"]
    y = (coords[:, None] / scale - center_y) / calibration["solar_radius_px"]
    radius = np.hypot(x, y)
    angle = np.arctan2(y, x)

    rng = np.random.default_rng(plate["seed"])
    clumps = Image.fromarray(rng.normal(0.0, 1.7, (320, 320)).astype(np.float32))
    grain = np.asarray(clumps.resize((SIZE, SIZE), Image.Resampling.BILINEAR))
    grain = grain + rng.normal(0.0, 0.85, radius.shape).astype(np.float32)
    field = 201.0 + 25.0 * (1.0 - np.exp(-np.power(radius / 4.2, 2.2)))

    # The Sobral negative has two unequal wings and a shorter polar fringe.
    wings = (0.97 * plume(angle, -2.16, 0.53) + 0.43 * plume(angle, -2.91, 0.26)
             + 0.76 * plume(angle, 0.70, 0.49) + 0.37 * plume(angle, 1.24, 0.24))
    # Narrow rays branch within the wings as they leave the limb.
    drift = np.maximum(radius - 1.0, 0.0)
    rays = np.zeros_like(radius)
    for direction, width, bend, strength in (
        (-2.91, 0.060, -0.15, 0.47), (-2.50, 0.048, -0.06, 0.70),
        (-2.25, 0.043, 0.08, 0.90), (-1.98, 0.057, 0.19, 0.86),
        (-1.55, 0.047, 0.10, 0.41), (-0.69, 0.057, -0.10, 0.35),
        (0.36, 0.059, -0.09, 0.62), (0.68, 0.044, -0.03, 0.85),
        (0.91, 0.047, 0.18, 0.98), (1.23, 0.063, 0.25, 0.68),
        (2.26, 0.056, -0.18, 0.43), (2.65, 0.061, 0.12, 0.44),
    ):
        rays += strength * plume(angle, direction + bend * drift, width)

    reach = np.minimum(2.48, 1.64 + 0.63 * wings + 0.33 * rays)
    taper = 1.0 - smoothstep(1.02, reach, radius)
    corona = (119.0 + 13.0 * wings + 9.0 * rays) * np.exp(-drift * (1.38 - 0.42 * wings))
    negative = field - corona * taper

    # Carry three of the short rays into faint tails visible on the bench plate.
    # Keep the dense limb and the surrounding field set by the short corona.
    onset = smoothstep(1.10, 1.75, radius)
    for direction, width, bend, strength, tip in (
        (-2.50, 0.085, -0.06, 19.0, 3.88),
        (-2.25, 0.065, 0.08, 15.0, 3.57),
        (0.68, 0.098, -0.03, 17.0, 3.78),
    ):
        tail = 1.0 - smoothstep(2.28, tip, radius)
        negative -= strength * plume(angle, direction + bend * drift, width) * onset * tail

    disc = 228.0 - 3.0 * radius + 1.4 * x - 1.3 * y
    limb = smoothstep(0.995, 1.012, radius)
    negative = disc * (1.0 - limb) + negative * limb + grain

    for index, (star_x, star_y) in enumerate(plate["eclipse_centroids_px"]):
        star_x *= scale
        star_y *= scale
        sigma = (0.74 - 0.028 * index) * scale
        extent = int(np.ceil(4.0 * sigma))
        rows = slice(int(star_y) - extent, int(star_y) + extent + 1)
        cols = slice(int(star_x) - extent, int(star_x) + extent + 1)
        squared = np.square(coords[cols][None, :] - star_x) + np.square(coords[rows, None] - star_y)
        negative[rows, cols] -= (161.0 - 5.0 * index) * np.exp(-0.5 * squared / sigma**2)

    pixels = np.rint(negative).clip(0, 255).astype(np.uint8)
    Image.fromarray(pixels).save(ASSETS / "eclipse_negative.png")


if __name__ == "__main__":
    build()
