# Act 2 sources

| Surface or asset | Author and source | Licence | Date used |
| --- | --- | --- | --- |
| Cream-painted cabin panelling | Rob Tuytel, [White Planks Clean](https://polyhaven.com/a/white_planks_clean), Poly Haven. 2K diffuse converted to luminance under the cream paint tint, OpenGL normal and roughness. | CC0 1.0 | 2026-12-08 JST |
| Cabin sole and weather deck | Dimitrios Savva, [Wood Floor Deck](https://polyhaven.com/a/wood_floor_deck), Poly Haven. 2K diffuse converted to luminance and lightened, OpenGL normal and roughness. | CC0 1.0 | 2026-12-08 JST |
| Open door, steel fittings, dividers and brass microsurface | Rob Tuytel, [Metal Plate 02](https://polyhaven.com/a/metal_plate_02), Poly Haven. 2K OpenGL normal and roughness with scene-defined finish colours. The brass uses the bench's lacquered brass colour. | CC0 1.0 | 2026-12-08 JST |
| Coat and cuff | colormass (photography) and Rico Cilliers (processing), [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), Poly Haven. 2K diffuse and OpenGL normal. | CC0 1.0 | 2026-12-08 JST |
| Chart table, chest, shelves and bindings | Dimitrios Savva, [Wood Table Large](https://polyhaven.com/a/wood_table_large), Poly Haven. Reuses the bench's 2K diffuse, OpenGL normal and roughness. | CC0 1.0 | 2026-12-08 JST |
| Chart and book edges | ambientCG, [Paper 001](https://ambientcg.com/view?id=Paper001). Reuses the bench's 2K colour and roughness. | CC0 1.0 | 2026-12-08 JST |
| Cabin, lamp, coat and dividers meshes, bulb glass, floor finish, sea and sky | Eddington 1919 contributors, [Blender geometry](build_cabin.py), [bulb glass shader](bulb_glass.gdshader), [floor finish shader](sole.gdshader) and [sea and sky shader](night_sea.gdshader). | CC0 1.0 | 2026-12-08 JST |
| Chart and pencil predictions | Eddington 1919 contributors, [hand-drawn pencil paths](assets/pencil_predictions.svg) and the [1919 Hyades field](../../astronomy/LICENSES.md), from ESA/NASA Hipparcos, Tycho-2 and NASA/JPL Horizons. | CC0 strokes and geometry, public-domain positions | 2026-12-08 JST |

## Chart and night sky data

`field_1919.json` contains a numerical extract of the ESA/NASA GSFC [Hipparcos Main Catalog](https://data.nasa.gov/dataset/hipparcos-main-catalog) via the [HEASARC TAP service](https://heasarc.gsfc.nasa.gov/xamin/vo/tap/). The NASA dataset identifies the U.S. Government Works license. The extract uses `hip_number`, `ra`, `dec`, `pm_ra`, `pm_dec` and `vmag`. The J1991.25 ICRS positions were propagated to 1919 with catalogue proper motion. The chart supplements the shared field with stars of Johnson V ≤ 7.1 in RA 4h05m–4h50m and Dec +14° to +28°. The Sun uses the shared Horizons ICRF position and apparent disc radius at 14:15 UT on 29 May 1919.

Doorway directions and the lunar phase and diameter were computed with [PyEphem 4.2.1](https://rhodesmill.org/pyephem/quick.html) and its default refraction at 00:51 UT on 9 March 1919. The observer at 52.7° N, 5.2° W is a route estimate. The scene's estimated starboard bearing is 254.4° along −Z. The Moon is 49.01% illuminated, 32.14′ wide, at azimuth 289.88°, altitude 11.69°. Hipparcos stars in the rendered sector use their topocentric directions and Johnson V ≤ 4.8. Aldebaran is at azimuth 291.97°, altitude 4.17°, about 8.8° from the Moon by the geocentric separation used in the sailing table.

Player hand, cuff and sleeve use the [shared player asset](../../assets/player_hand/LICENSES.md).
