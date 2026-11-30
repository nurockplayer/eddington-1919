# Headscarf worker, cheering

OpenAI ImageGen (built-in), 2026-12-01 JST.

Reference: [`sundy_figure_sheet.png`](sundy_figure_sheet.png), cropped to the original looking-up pose.

## Prompt

> Create one RGBA sprite sheet with three new full-body copperplate engravings of exactly this same adult Black São Toméan worker at the Roça Sundy eclipse camp on Príncipe in 1919. Reference is the exact person and style anchor. The woman wearing a tied cloth headscarf, light buttoned rolled-cuff blouse, long work skirt and apron, practical leather boots. Preserve their facial features, body proportions, hair and garments. Left to right in three even columns: (1) working: standing firmly and bracing a short upright rough-hewn shelter support with both hands, a single plain length of timber ending just above her head and at her feet; (2) cheering: smiling in relief and clapping, two hands meeting clearly in front of upper chest, chin raised; (3) kneeling: kneeling on both knees, both hands resting naturally on her lap, face turned and chin lifted to watch the sky. All three separate, ample fully transparent gutters, same anatomical scale with the kneeling figure naturally lower, full hands and shoes visible, three-quarter view. Realistic and dignified. Use the reference's brown-black engraved contour lines and very fine directional crosshatching on warm pale ivory in the figure interiors; all tone by line density. Output a genuinely transparent background around each silhouette including arm and leg gaps. No cast shadows, ground plane, scenery, frame, wash, lettering, labels or numbering.

## Post-processing

Cut column 2 from the generated three-pose row, trimmed to the subject and kept the generated alpha with slight fringe cleanup. Resampled all three poses by one factor so the standing work pose is 584 px tall, matching the original cutout scale. Exported RGBA.
