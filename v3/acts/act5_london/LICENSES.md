# Act 5 sources

| Asset | Source and author | Licence | Reused or made |
| --- | --- | --- | --- |
| Room, furniture, slide geometry, and anonymous portrait paint | Eddington 1919 contributors. [Scene construction](meeting_room.gd) and [original portrait placeholder](assets/anonymous_portrait.jpg). Photo used as a layout reference only. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 2026-12-08 JST |
| Lantern geometry, carbon arc, and reflector | Eddington 1919 contributors, [procedural scene construction](meeting_room.gd) and [reflector shader](louvre_reflector.gdshader). Period construction references were the Science Museum Group's [black enamel magic lantern](https://collection.sciencemuseumgroup.org.uk/objects/co8086685) and Museums Victoria's [William Hume projector](https://collections.museumsvictoria.com.au/items/1258660). The model reuses the Metal Plate 02 maps below. | CC0 1.0 | 2026-12-08 JST |
| [seated_audience.glb](assets/seated_audience.glb), all six figures and both mesh densities | Data Collection AB and MakeHuman Community, [MakeHuman CC0 system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html). Uses the bundled MakeHuman base, macros and game-engine rig, the `male1591` proxy, `male_elegantsuit01`, `male_casualsuit01`, `female_elegantsuit01`, `short01`, `short02`, `short03`, and `ponytail01`. Stiff bands, beard shading, poses, palette and hair edits by Eddington 1919 contributors. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 2026-12-08 JST |
| [Eclipse negative](assets/eclipse_negative.png) on the Act 4 glass and Act 5 slide and screen | Eddington 1919 contributors. [Procedural generator](assets/build_eclipse_negative.py) reads the game's [plate registration](../../../slice3d/assets/plates/principe_oxford.json). Corona shape reference was the Sobral 4-inch negative of 29 May 1919, Plate I in Dyson, Eddington & Davidson (1920), [public-domain reproduction](https://commons.wikimedia.org/wiki/File:1919_eclipse_negative.jpg). | CC0 1.0 | 2026-12-08 JST |
| Varnished wood surfaces | Dimitrios Savva, [Wood Table Large](https://polyhaven.com/a/wood_table_large), Poly Haven. Existing 2K bench diffuse, OpenGL normal, and roughness. | CC0 1.0 | 2026-12-08 JST |
| Iron and lacquered brass microsurface | Rob Tuytel, [Metal Plate 02](https://polyhaven.com/a/metal_plate_02), Poly Haven. Existing 2K OpenGL normal and roughness with the bench's lacquered brass colour. | CC0 1.0 | 2026-12-08 JST |
| Cushions, coats, and cuff | colormass (photography) and Rico Cilliers (processing), [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), Poly Haven. Existing 2K diffuse and OpenGL normal. | CC0 1.0 | 2026-12-08 JST |

Player hand, cuff and sleeve use the [shared player asset](../../assets/player_hand/LICENSES.md).

The audience reuses the existing wool scans at runtime. The GLB ships baked geometry and vertex colours only. MPFB is a build tool. The rig, targets and system meshes use the checks in the [people pipeline](../../../art/people/LICENSES.md).

Run the [pinned MPFB setup](../../../art/pipeline/setup_mpfb.sh), source its `--env` output, then bake from the repo root with

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/acts/act5_london/assets/build_seated_audience.py
```
