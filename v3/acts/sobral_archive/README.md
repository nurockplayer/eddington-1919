# Sobral plate archive

After importing the Godot project, run `v3/acts/sobral_archive/play_sobral.sh`. Click a crate or press **1 / 2** to select an instrument. Click the loupe or press **Space** to blink between the May eclipse and July comparison. Drag the brass weight or use the **arrow keys**. Click the ledger stamp or press **Enter** to file the current calculation.

The ledger gives the astrograph a hypothetical 0.12″ probable error for the weighting exercise. With both inputs on the same probable-error scale, the exercise multiplies the astrograph's inverse variance by the register setting. This models a change in its precision. The combined probable error describes that model, while the actual May plate scale remains uncertain.

The scene exposes the filed snapshot as `ledger_record` and emits `stance_recorded` with `astro_weight`, `stance`, `deflection_arcsec` and `probable_error_arcsec` for the Burlington House integration. The snapshot belongs to the running scene.

Rebuild the props from the project root.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python v3/tools/blender_gen/sobral_archive/generate.py -- v3/acts/sobral_archive/assets
```

The May and July samples use the star positions in Table I of the 1920 report. The glass and the archive labels are reconstructions. [Dyson, Eddington & Davidson, 1920, §§5, 10, 16 and 23–25](https://doi.org/10.1098/rsta.1920.0009)
