"""Bake the two historical skies from the HEASARC Hipparcos TAP VOTable."""
from pathlib import Path
import sys
import warnings

import astropy.units as u
import numpy as np
from astropy.coordinates import AltAz, EarthLocation, SkyCoord
from astropy.io.votable import parse_single_table
from astropy.time import Time
from astropy.utils import iers
from erfa import ErfaWarning

iers.conf.auto_download = False
# Before modern IERS tables the UTC approximation is sufficient for 0.1 degree.
warnings.filterwarnings("ignore", category=ErfaWarning)
warnings.filterwarnings("ignore", message="Tried to get polar motions")
table = parse_single_table(sys.argv[1]).to_table()
assert len(table) > 8000, "Expected the complete V <= 6.5 query"
epoch = Time(1991.25, format="jyear")
site = EarthLocation.from_geodetic(0.0937 * u.deg, 52.2145 * u.deg, 20 * u.m)
pm_ra = table["pm_ra"].filled(0)
pm_dec = table["pm_dec"].filled(0)
coordinates = SkyCoord(ra=table["ra"], dec=table["dec"])
galactic_pole = SkyCoord(l=0 * u.deg, b=90 * u.deg, frame="galactic")
reference_ids = {20205, 20455, 20648, 20885, 20889, 20894, 21421}

for name, time in [("january", "1918-01-12T20:45:00"), ("february", "1918-02-18T19:15:00")]:
    date = Time(time)
    frame = AltAz(obstime=date, location=site, pressure=0 * u.hPa)
    elapsed = date.jyear - epoch.jyear
    moved = SkyCoord(
        ra=coordinates.ra + elapsed * u.yr * pm_ra.quantity / np.cos(coordinates.dec),
        dec=coordinates.dec + elapsed * u.yr * pm_dec.quantity,
    ).transform_to(frame)
    pole = galactic_pole.transform_to(frame)
    stars = []
    for row, alt, az in zip(table, moved.alt.deg, moved.az.deg):
        # The dome's southern slit and its continuation across the zenith.
        if alt < 8 or (alt < 65 and not 115 < az < 255):
            continue
        hip, magnitude, color = row["hip_number", "vmag", "bv_color"]
        stars.append(f"{hip}, {alt:.5f}, {az:.5f}, {magnitude:.2f}, {color if not np.ma.is_masked(color) else 0.65:.2f}")
        if hip in reference_ids:
            print(name, hip, f"{alt:.5f}, {az:.5f}")
    output = Path(__file__).with_name(f"{name}_sky.tres")
    output.write_text(
        '[gd_resource type="Resource" format=3]\n\n[resource]\n'
        f'metadata/galactic_pole = Vector2({pole.alt.deg:.5f}, {pole.az.deg:.5f})\n'
        f'metadata/stars = PackedFloat32Array({", ".join(stars)})\n'
    )
