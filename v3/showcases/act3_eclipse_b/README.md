# Príncipe · The Storm Eye

Contender B depicts the eclipse expedition at Roça Sundy on 29 May 1919. The low sun, lunar disc scale, storm opening and 60-second timing are cinematic choices. The optional grid exaggerates the predicted 1.75″ deflection at the solar limb for visibility. The stars evoke the Hyades field used in the expedition. [NASA Cosmic Times](https://imagine.gsfc.nasa.gov/educators/programs/cosmictimes/online_edition/1919/eclipse.html)

From the repository root, open the showcase with Godot 4.7 Forward+.

```sh
./v3/showcases/act3_eclipse_b/play.sh
```

- **Space** starts the 60-second eclipse sequence from the current camera.
- **1–5** select Storm Front, Baily’s Beads, Totality, Glass Plate and Third Contact. Each selects its eclipse moment.
- **E** slides the plate holder into or out of the astrograph. **C** actuates the shutter and flashes with a plate in place.
- **G** toggles the light-bending diagram.

Capture renders five clean 1920 × 1080 PNGs in a Forward+ window and exits.

```sh
./v3/showcases/act3_eclipse_b/play.sh --capture-dir /absolute/path/to/captures
```

Rebuild the embedded CC0 models and 2K textures with Blender 5.3.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/act3_eclipse_b/tools/build_assets.py
```

The showcase reads the GLBs directly so the launcher and headless tests can load the models without an editor import.
