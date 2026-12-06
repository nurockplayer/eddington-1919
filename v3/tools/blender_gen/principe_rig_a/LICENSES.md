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

The v67 plate-end finish uses [White Oak Veneer](https://polyhaven.com/a/white_oak_veneer) by Jenelle van Heerden (Poly Haven, CC0, adapted 2026-12-07 JST). The registered diffuse, OpenGL normal and roughness crops retain the source's 0.50 m scale at 4 texels/mm for the breech and 6 texels/mm for the holder panel and slide. The crops are toned for dark oil, with roughness and colour changes at handling points and recessed joints. The cap ends use CC0 growth-ring detail made for this model over the oak scan. The v65 fine-grain derivative remains on the holder's rails and stiles only. The carrier-guide chip map was made for Eddington 1919 on 2026-12-07 JST and is CC0.

The follow-up uses the same scans and scale. The cap atlas shows growth rings on the dovetail shoulders and ends. The colour and roughness maps carry local burnishing and grime where the boards meet, travel and are handled. The slide retains the scan's pores with less broad figure. The holder frame and slide grip use a darker grade of the existing fine-grain frame scan.
