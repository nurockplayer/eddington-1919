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

The v67 and v68 plate-end finishes use [White Oak Veneer](https://polyhaven.com/a/white_oak_veneer) by Jenelle van Heerden (Poly Haven, CC0, adapted 2026-12-07 JST). The registered diffuse, OpenGL normal and roughness crops preserve the source's 0.50 m scale. At 1K they use 2 texels/mm on the breech and 3 texels/mm on the holder and slide. The breech colour atlas stays at 2K and 4 texels/mm. Its cap ends share one end-grain tile with CC0 growth-ring and rebate grime detail made for this model. The slide uses a straight-grained crop along its travel, with burnished top and bottom tracks, and shares its atlases with the holder panel. The holder frame and slide grip use a darker grade of the v65 fine-grain map. The CC0 carrier-guide map was made for Eddington 1919 on 2026-12-07 JST. The paint is retoned around the original chips.

The plate-end wear pass of 2026-12-07 JST reuses those White Oak Veneer scans for the breech, panel, blade, carrier frame and grip. The visible panel and blade faces use the original registered 2K crops at 6 texels/mm. [wood_wear.py](wood_wear.py) bakes the scans into padded face islands with grime measured from neighbouring parts, broken wear on handled edges, and dark growth rings on crosscuts. Eddington 1919 made the geometry-dependent wear, scores and end grain under CC0 1.0. The pulls use the lacquered brass and roughness scan listed above.
