# Player hand asset licences

| Asset | Source and author | Licence | Verified |
| --- | --- | --- | --- |
| Right-hand anatomy and skin weights | MakeHuman Community's [MPFB 2.0.18](https://extensions.blender.org/add-ons/mpfb/), `data/3dobjs/base.obj` and the bundled `game_engine` weights. Data Collection AB, Joel Palmius, Jonas Hauquier and MakeHuman contributors. See the [people pipeline ledger](../../../art/people/LICENSES.md). | CC0 1.0 | 2026-12-08 JST |
| Skin with nail beds and palm creases | [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html), `skins/young_caucasian_male2/young_lightskinned_male_diffuse2.png`. Data Collection AB and MakeHuman Community. The source material header explicitly releases it as CC0. | CC0 1.0 | 2026-12-08 JST |
| Coat diffuse and normal | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), colormass and Rico Cilliers / Poly Haven. | CC0 1.0 | 2026-12-08 JST |
| Cuff diffuse and normal | [Rough Linen](https://polyhaven.com/a/rough_linen), colormass and Rico Cilliers / Poly Haven. Uses the neutralised diffuse already shipped in Act 3 and a 1K copy of its normal. | CC0 1.0 | 2026-12-08 JST |
| Pose edits, tendon relief, shirt cuff, and coat sleeve | Eddington 1919 contributors, [Blender source](build_player_hand.py). | CC0 1.0 | 2026-12-08 JST |

Build the geometry with `tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python v3/assets/player_hand/build_player_hand.py -- <unpacked-mpfb-directory>`. The MakeHuman inputs match the archive pins in [setup_mpfb.sh](../../../art/pipeline/setup_mpfb.sh). Blender bakes the three poses at metre scale into one skin mesh and two shape keys. Godot applies the textures in the shared scene.
