# Act 1 asset provenance

| Asset | Author and source | Licence | Date |
| --- | --- | --- | --- |
| Observatory, shutters, desk and telescope blockout | Original geometry by the Eddington 1919 contributors. Dimensions from [G. B. Airy's 1844 description](https://www.polyomino.org.uk/northumberland-telescope/1844book/) and [J. Basire's Plate XIX section](https://www.royalobservatorygreenwich.org/articles.php?article=1300), used as references. | CC0 1.0 | 2026-12-04 JST |
| Desk lamp | Eddington 1919 contributors, existing [slice3d lamp](../../../slice3d/scenes/lamp.tscn). | Existing repository asset | 2026-12-04 JST |
| Floor, posts, rafters and secondary timbers | [Wooden Planks](https://polyhaven.com/a/wooden_planks), Charlotte Baglioni (photography) and Dario Barresi (processing), Poly Haven. 2K diffuse, OpenGL normal and roughness. | CC0 1.0 | 2026-12-07 JST |
| Painted zinc, hoop iron, fixings, limewashed brick and arch geometry | Eddington 1919 contributors, original procedural [geometry](act1_dome.gd) and [surface shader](shell_finish.gdshader). [Airy's 1844 account](https://www.polyomino.org.uk/northumberland-telescope/1844book/) and Plate XIX used as reference. | CC0 1.0 | 2026-12-07 JST |
| Desk top | [Wood Table Large](https://polyhaven.com/a/wood_table_large), Dimitrios Savva, Poly Haven. Diffuse, OpenGL normal and roughness maps from the bench. | CC0 1.0 | 2026-12-07 JST |
| Ledger pages | [Paper 001](https://ambientcg.com/view?id=Paper001), ambientCG. Colour and roughness maps from the bench. | CC0 1.0 | 2026-12-07 JST |
| Observing book ink and ruling | Original lettering, rules and fictional English entries by the Eddington 1919 contributors, baked onto Paper 001. The date follows the Act 1 moonless sky. [G. B. Airy's 1844 description](https://www.polyomino.org.uk/northumberland-telescope/1844book/) is the reference for the Northumberland circle's right-ascension readings. The times and readings are authored for the scene. | CC0 1.0 | 2026-12-08 JST |
| January and February stars | ESA Hipparcos mission, [NASA HEASARC Hipparcos Main Catalogue](https://heasarc.gsfc.nasa.gov/W3Browse/all/hipparcos.html). The committed tables contain derived directions and factual photometry. | Public-domain factual data via the [NASA Open Data release](https://data.nasa.gov/dataset/hipparcos-main-catalog) | Retrieved 2026-12-04 JST |
| Sky gradient, Moon disc and diffuse winter Milky Way | Eddington 1919 contributors, original procedural shader. The Galactic latitude band uses the astrometric Galactic pole for each observing time. | CC0 1.0 | 2026-12-04 JST |

The horizontal frames are Cambridge Observatory (52.2145° N, 0.0937° E) at
1918-01-12 20:45 GMT and 1918-02-18 19:15 GMT. To reproduce the tables, send
this ADQL query to the [HEASARC TAP endpoint](https://heasarc.gsfc.nasa.gov/xamin/vo/tap/sync)
with `REQUEST=doQuery` and `LANG=ADQL`, then run
`python bake_catalog.py hip.xml` with Astropy installed.

```sql
SELECT hip_number, ra, dec, pm_ra, pm_dec, vmag, bv_color
FROM hipparcos WHERE vmag <= 6.5 ORDER BY hip_number
```

The bake applies proper motion from J1991.25 and transforms to topocentric
AltAz using Astropy/ERFA with pressure set to zero. The committed subset
covers the southern slit and the high sky across the zenith.
