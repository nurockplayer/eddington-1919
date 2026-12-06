# Príncipe rig assets

The geometry in [generate.py](generate.py) and [geometry.py](geometry.py) was made for Eddington 1919 on 2026-12-04 JST and published under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The following [scan derivatives](scans/) were prepared on 2026-12-05 JST from 1K JPG sources.

| Maps embedded in the GLB | Original scan | Adaptation |
| --- | --- | --- |
| Pine colour | [Stained Pine, Poly Haven CC0](https://polyhaven.com/a/stained_pine) | Crop inside one board, mirror-tile and tone for bare softwood |
| Oak and ebonised oak colour | [Oak Wood Planks, Poly Haven CC0](https://polyhaven.com/a/oak_wood_planks) | Crop inside one board, mirror-tile and tone for the darker breech, V-blocks and controls |
| Painted steel and black iron roughness | [Metal 032, ambientCG CC0](https://ambientcg.com/view?id=Metal032) | Compress roughness variation for quiet finishes |
| Brass roughness | [Surface Imperfections 001, ambientCG CC0](https://ambientcg.com/view?id=SurfaceImperfections001) | Compress the opacity scan into a shallow roughness range under the lacquer |
| Stone colour, roughness and OpenGL normal | [Worn Rock Natural 01, Poly Haven CC0](https://polyhaven.com/a/worn_rock_natural_01) | Neutralise colour and reduce normal strength on the dressed blocks |
| Cardboard colour | [Cardboard 001, ambientCG CC0](https://ambientcg.com/view?id=Cardboard001) | Crop intact outer liner, mirror-tile and tone grey-brown |

The model round of 2026-12-07 JST uses a single strip of the Poly Haven oak scan for `breech_oiled`, `breech_end`, `carrier_oak` and `slide_oak`. The strip runs with the length of each board. The derivatives change the oil tone and contrast, with local brightening where the cheek corners and slide tracks are rubbed. The revised ambientCG steel roughness expands the contrast of the existing Metal 032 scan. The Cardboard 001 derivative suppresses the stripes in the outer liner and keeps a low-contrast grey-brown fibre surface.

The v65 plate-end finish combines detail from those oak derivatives with straight open pores, dark seams and pale handling wear. The carrier-guide chip map was made for Eddington 1919 on 2026-12-07 JST and is CC0.
