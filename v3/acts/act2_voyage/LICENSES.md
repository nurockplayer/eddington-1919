# Act 2 asset provenance

The original assets below are generated for this act and dedicated to the public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The act bundles no external models, image textures, fonts or audio.

| Asset | Origin |
|---|---|
| `assets/porthole.glb` | Blender geometry, UVs and PBR materials for the turned frame, fasteners and wing nuts |
| `assets/cabin_lamp.glb` | Blender geometry, UVs and PBR materials for the gimbals, reservoir and chimney |
| `assets/dividers.glb` | Blender geometry, UVs and PBR materials for the hinge, screw, legs and points |
| `assets/comparator.glb` | Blender geometry, UVs and PBR materials for the rails, vernier, sliding convex glass and selector |
| Bulkhead, desk, furnishings, plaques and wick | Godot meshes and procedural mahogany material |
| Atlantic and twilight | Godot procedural sky and Gerstner-wave shaders, with a generated 32 × 32 gradient for the spray droplets |
| Hyades chart | Godot procedural rendering of the public-domain numerical coordinates and magnitudes in Table I of Dyson, Eddington and Davidson (1920), with the Príncipe solar centre from the errata. [Report, p. 293](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf#page=3) · [Royal Observatory Greenwich errata](https://www.royalobservatorygreenwich.org/articles.php?article=1283) |
| In-world inscriptions | Host system serif via Godot `SystemFont` |

From the repository root, regenerate the four meshes with:

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/act2_voyage/generate.py -- v3/acts/act2_voyage/assets
```
