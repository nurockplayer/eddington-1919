# Ridge landscape

Original generated assets, OpenAI imagegen (built-in), 2026-12-22. No external inputs. The bay is a distant panorama. The four other textures are mapped to geometry.

## bay.png

A very wide 2.2:1 cinematic panoramic matte photograph for an original high-end realistic 3D expedition game background. Príncipe island in the Gulf of Guinea viewed from a high cliff 180m above the sea, looking far out over a breathtaking tropical indigo and turquoise Atlantic bay and a chain of overlapping emerald jungle covered headlands and distinctive sheer volcanic spires. Horizon about 48 percent down, left quarter is a tall iconic stone needle, bright ocean and tiny bright white breakers weave deep into the distance in center, blue hazy mountains and green island jungle on right and across bottom. The closest land is 600m away, all elements far away. Upper half filled with blue sky with soft sculptural white sunlit cumulus and a few grey retreating rain clouds. Vivid warm daylight after rain through broken clouds. Sun high off frame right. Photographic natural history location plate, grounded colors, tactile realism, incredible spatial depth. Absolutely no nearby foreground objects, no nearby trees, no roofs, no road, no visible sun or eclipse, no people, buildings, letters or UI. Full bleed image to be used as distant environment, not concept art or painting.

## basalt.png

Rain-black irregular blocks of tropical volcanic basalt with broken fractured planes and long horizontal fissures, charcoal grey with hints of warm russet and slate, lush fresh emerald moss and tiny ferns filling some of the cracks and shelves. Face of a steep humid jungle cliff, covers 3 meters wide. Square 1:1 full bleed seamless repeating PBR albedo texture for a AAA adventure game environment. Photogrammetric, orthographic straight-on closeup, completely even diffuse overcast light, no cast shadows, neutral exposure, no scene or horizon or text, no borders, edges seamlessly tile in both directions.

## trail.png

An old ruined Portuguese plantation trail on Príncipe after light rain, seen directly from above, irregular broad roughly flat dark warm grey stones laid in reddish umber wet earth, inlaid small gravel and patches of moss with a handful of small fallen yellow and russet leaves. Old worn hiking footpath made of uneven flagstones, no borders. Covers 2.8 m wide. Square 1:1 full bleed seamless repeating PBR albedo texture for a AAA adventure game environment. Photogrammetric, orthographic straight-on closeup, completely even diffuse overcast light, no cast shadows, neutral exposure, no scene or horizon or text, no borders, edges seamlessly tile in both directions.

## timber.png

Brown, golden sienna and grey weathered tropical hardwood planks from an old steamship. Individual continuous horizontal planks aligned left to right, faint grooves between them, no nails, end joints or cuts. Dense, worn wood fibres and worn rich colors, faint moisture. Square 1:1 full bleed seamless repeating PBR albedo texture for a AAA adventure game environment. Photogrammetric, orthographic straight-on closeup, completely even diffuse overcast light, no cast shadows, neutral exposure, no scene or horizon or text, no borders, edges seamlessly tile in both directions.

## banana.png

Single large beautiful broad green tropical banana leaf texture, wet with water droplets, with a central yellow green vein running vertically from exactly bottom centre to top centre and gently curving striations radiating out symmetrically towards the sides. Only lush variegated olive, grass green and deep emerald leaf surface, no background, edges or tears. Entire frame is covered by the leaf from edge to edge. Square 1:1 full bleed seamless repeating PBR albedo texture for a AAA adventure game environment. Photogrammetric, orthographic straight-on closeup, completely even diffuse overcast light, no cast shadows, neutral exposure, no scene or horizon or text, no borders, edges seamlessly tile in both directions.

## Existing expedition assets

The rig uses the [Príncipe telescope](../assets/models/principe_rig_a_LICENSES.md). The normal maps, fabric and leather come from [Cambridge](../acts/act1_cambridge/LICENSES.md), [Príncipe](../acts/act3_principe/LICENSES.md) and [the journal](../journal/LICENSES.md). The clothing, props, vegetation and trail are built at runtime in GDScript. The shaders animate the water and leaves.

## Observer and Kit

The two ridge portraits use Sean Buckley and Olaf Delgado-Friedrichs’ [Vitruvian](https://github.com/Upliner/CharMorph-Vitruvian/tree/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44), [CC0](https://github.com/Upliner/CharMorph-Vitruvian/blob/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44/config.yaml#L1-L4). The GLBs contain adapted head and neck geometry, expression targets, brow and scalp guides converted to strips, eyes, mouth and skin maps. The secondary [Human Head](https://grab3d.com/models/anatomy/human-head/) by Grab3D (CC0-1.0) supplies facial relief and the textured hair underlayer. The runtime body adapts the 52-joint Mixamo layout bundled with [MPFB](../../art/people/LICENSES.md). The ridge controllers combine optional Adobe Mixamo performances with terrain contact, climbing and hand poses. The Mixamo performances are separate from the CC0 character assets. See [the build notes](../../tools/hero/README.md) for source inputs and conversion.

## Character pass

Two original OpenAI imagegen (built-in) materials, 2026-12-22. The original face atlas is retained for the archived canopy studies. Neither figure is based on a particular performer. The expedition clothing also uses [the voyage metal normal map](../acts/act2_voyage/LICENSES.md).

### portraits.png

A production character texture reference sheet, horizontal aspect ratio 2:1, two equal-sized uncluttered orthographic facial scan photographs side by side. Two different fictional adult male members of a 1919 British field astronomy expedition, shot as straight-on biometric head scans. Left man is 37 years old, weathered olive tan face, narrow dark moustache neatly trimmed, 3 day stubble, brown hair swept back, slightly receding temples, strong brow, slight crow's feet. Right man is a younger 29 year old assistant, fair ruddy complexion, freckles, ginger brown windswept wavy short hair, clean shaven strong square jaw, sandy brows. Both faces are true frontal facing viewer, absolutely level, ears visible, relaxed lips closed, no glasses or headwear. Even ambient diffused flat studio light, no dramatic lighting, no shadows, real pores, neutral expressions, realistic high definition 3D scan albedo. Close crop to skull with bottom of chin near bottom edge, top of head near top edge. Plain middle grey background. No labels or lines or text or icons. Two faces only.

### saddle.png

Square aspect. Photogrammetry PBR albedo texture of a single large piece of antique oil tanned saddle leather in rich warm cognac brown, vintage expedition baggage trunk, rain stained, rubbed paler at exposed areas, darker water spots, small scuff marks and hairline scratches, lovely warm rich uneven patina, slight natural folds in grain, clear and tactile, life size area 40 by 40 centimeters. Uniform diffuse lighting, no shadows. Seamless tileable. Absolutely no edges, no seams, no buckles, no illustrations or labels or letters. Full bleed macro orthographic material scan only.

## Rainforest and falls

The canopy, curved branches, lianas, ferns and broken ledges are original 3D geometry generated at scene creation. The bark uses timber.png and the foliage uses banana.png. Basalt is projected in world space. FastNoiseLite seed 529 supplies a shared, seamless scalar field for moss, wet rock, flowing water and spray. The waterfall meshes carry flight time and distance across the stream in their UVs. No new source images or third-party assets were added for this pass.
