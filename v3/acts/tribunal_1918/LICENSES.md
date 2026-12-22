# Tribunal 1918 asset licenses

All artwork and audio shipped with this act are available under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| Assets | Source |
| --- | --- |
| Oak in `desk.glb` and `room.glb` | Jenelle van Heerden, [Oak Veneer 01](https://polyhaven.com/a/oak_veneer_01), Poly Haven |
| Leather in `desk.glb` | [Leather 038](https://ambientcg.com/view?id=Leather038), ambientCG |
| Linen in `folder_base.glb` and `folder_cover.glb` | colormass and Rico Cilliers, [Rough Linen](https://polyhaven.com/a/rough_linen), Poly Haven |
| Meshes, rain window, paper artwork, stamp thud, and church bells | Original work for this act, dedicated to the public domain under CC0 1.0 |

The GLBs embed 1K diffuse, normal, and roughness maps. The paper lettering uses fonts from the player’s system.

To regenerate the meshes and audio, put the scans in a local source directory. Use the 1K JPG diffuse, `nor_gl`, and roughness downloads for the Poly Haven assets. Use `Color`, `NormalGL`, and `Roughness` from the 1K JPG Leather 038 archive. Keep their original filenames and pass that source directory as the first argument.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup \
  --python v3/tools/blender_gen/tribunal_1918/generate.py -- \
  "$scan_dir" v3/acts/tribunal_1918/assets
```

The dossier uses original summaries of the June and July hearings and marks the declarations, official imprint, Home Office packet, and manifest as reconstructions. [Tribunal journey script](../../../docs/design/journey/TRIBUNAL.md) · [Cambridge Daily News transcriptions](https://www.royalobservatorygreenwich.org/articles.php?article=1289)
