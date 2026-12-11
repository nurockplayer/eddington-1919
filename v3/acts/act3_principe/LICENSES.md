# Act 3 sky and placeholder assets

| Asset or data | Source and author | Licence | Date |
| --- | --- | --- | --- |
| Sky, eclipse, canvas shelter, rig, metronome, bench and rainforest geometry | Original procedural art for this act | CC0-1.0 | 2026-12-04 JST |
| Rough Linen 2K normal and roughness | [Poly Haven Rough Linen](https://polyhaven.com/a/rough_linen), colormass (photography), Rico Cilliers (processing) | CC0-1.0 | 2026-12-07 JST |
| Roof linen 1K diffuse | [Poly Haven Rough Linen](https://polyhaven.com/a/rough_linen), colormass (photography), Rico Cilliers (processing). Neutralised and filtered for the wide roof. | CC0-1.0 | 2026-12-07 JST |
| Canvas seams, passage binding, folds, ties and roof hems | Original procedural geometry for this act, [shelter.gd](shelter.gd) | CC0-1.0 | 2026-12-07 JST |
| Shelter frame pine diffuse | [Poly Haven Stained Pine](https://polyhaven.com/a/stained_pine), Jenelle van Heerden (scan), Dario Barresi (processing). Rotated from the rig's bare-pine derivative for lengthwise grain. | CC0-1.0 | 2026-12-07 JST |
| Bench deal diffuse | [Poly Haven Stained Pine](https://polyhaven.com/a/stained_pine), Jenelle van Heerden (scan), Dario Barresi (processing). Contrast and colour grade of the shelter's bare-pine derivative. | CC0-1.0 | 2026-12-07 JST |
| Clearing diffuse, OpenGL normal and roughness, 1K | [Poly Haven Brown Mud 02](https://polyhaven.com/a/brown_mud_02), Rob Tuytel. Scaled to the scan's 1.3 m repeat. | CC0-1.0 | 2026-12-07 JST |
| Standing-water shapes and seaward bank relief | Procedural, authored in this directory for the Príncipe set. | CC0-1.0 | 2026-12-07 JST |
| Contact times and site coordinates | Dyson, Eddington and Davidson, [expedition report, §§27–29](https://zenodo.org/records/1432106/files/article.pdf#page=24) | Public-domain measurements | 1920 |
| Solar altitude and azimuth, angular radius and lunar track | Fred Espenak, [NASA GSFC Besselian elements](https://eclipse.gsfc.nasa.gov/SEbeselm/SEbeselm1901/SE1919May29Tbeselm.html) | Public-domain data | 2026-12-04 JST |
| W/X plate stars and offsets | Dyson, Eddington and Davidson, [expedition report, Table I, Diagram 1 and §35](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf), reconstructed in the Act 3 fact sheet | Public-domain measurements | 1920 |
| Volumetric cloud compositor | [SunshineClouds2](../../../addons/SunshineClouds2/UPSTREAM.md) | MIT | a73a80b |
| Daylight atmosphere scattering | Cory Petkovsek and Contributors, J. Cuéllar, [Sky3D v2.1.0](https://github.com/TokisanGames/Sky3D/tree/v2.1.0) | MIT, [license](LICENSE-Sky3D.txt) | v2.1.0 |
| Corona morphology and position-angle estimates | Crommelin & Davidson, [1919 observing report](https://doi.org/10.1093/mnras/80.1.12), and [Lisbon Príncipe print, fig. 2](https://www.mat.uc.pt/mpt2013/files/Artigo_STP_ING.pdf#page=16) | Original procedural rendering CC0-1.0. Historical plates used as references. | 2026-12-04 JST |
| Painted horizon strip | edd-art, from the original openai-image reference `act3-horizon-band-ref-v1.png`. [Generation prompt](prompt-act3-horizon-band-ref-v1.txt) and [art handoff](https://github.com/nurockplayer/eddington-1919/pull/1019#issuecomment-7454023193). | CC0-1.0 | 2026-12-06 16:56 JST |
| Pale v2 horizon masks | edd-art, generated from the painted horizon strip with `act3-horizon-strip-v1-pale-v2-build.py`. [Art handoff](https://github.com/nurockplayer/eddington-1919/pull/1035#issuecomment-7461441932). | CC0-1.0 | 2026-12-07 02:15 JST |

The timeline uses the expedition's calculated C2 14:13:05 GMT and C3 14:18:07 GMT. The
Sun positions use NASA's declination and local hour angle for the expedition coordinates.
The lunar track is linear between contact position angles derived from the Besselian
shadow offsets, with its radius fitted to the reported contact times. Position angles
run eastward from celestial north. Streamer and prominence angles are approximate
values from A3.6 and the art direction. The W/X star directions use the measured
east/north offsets about the mid-totality Sun for plate use. The observing sky has
no naked-eye stars during totality.

The horizon strip uses the full width of reference rows 554–678, ending at the sea horizon.
The RGB channels were multiplied by 0.95, 0.88 and 0.80, with values above 215 compressed
by half. Alpha fades in over the top 55 rows and the outer 140 pixels at each end.
