# SunshineClouds2

Runtime compositor and required shaders and textures from [Bonkahe/SunshineClouds2, a73a80b08fb37b255f8f10d49debd71e5541bd70](https://github.com/Bonkahe/SunshineClouds2/tree/a73a80b08fb37b255f8f10d49debd71e5541bd70), including the Godot 4.7 camera fix. See [LICENSE](LICENSE).

Act 3 drives the effect directly. The editor dock, demo scenes and autonomous driver are outside this runtime subset.

- `SunshineCloudsCompute.glsl` blends the upstream storm cloud shape, with a local density floor, into two eclipse layers. The broken lower deck retains its density across presets. The continuous upper sheet uses broad cells and oblique relief, and its optical density changes with the preset. The clearing effector cuts into both layers. The raymarch starts at a fixed half step to keep the sheet coherent between pixels, fades density per sample before it reaches the distance limit, and preserves accumulated opacity when a ray exits the slab. Zero accumulation skips history reads. Lighting averages use at least one sample as the divisor.
- At totality, the compute shader gives the lower deck and upper sheet separate twilight light levels. The sheet scatters a structured aureole centred on the Sun that gets wider and dimmer with optical density. The horizon supplies amber light to the underside of the lower deck. A separate warm, directional glow lights the clouds around the contact bead.
- `CloudsInc.comp` extends the camera uniform block with `minimum_cloud_shape`, `storm_weight`, `horizon_light` (RGB, also used to identify totality), and `contact_bead` (direction XYZ and intensity W). `SunshineClouds.gd` exposes those values to the scene, packs them into the matching extended uniform buffer, and defers rendering-device initialization until use.
- `SunshineClouds.gd` frees the seven accumulation textures before it reallocates them for a new render size; upstream cleared the array and leaked them on every resize.
