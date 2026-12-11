# Totality at Roça Sundy

Run `v3/showcases/act3_eclipse_a/play.sh` from the repository root with Godot
4.7.2. The showcase opens on the approaching storm.

| Key | Action |
| --- | --- |
| Space | Play or pause the 60-second sequence |
| 1–5 | Jump to storm, diamond ring, totality, light deflection or the plate breech |
| E | Insert or withdraw the glass plate holder |
| C | Open or close the shutter. Closing records an exposure when a seated plate received light during a clear window |
| G | Toggle the deflection diagram |
| F12 | Save five 1920×1080 PNGs to `user://act3-eclipse-captures` and exit |
| Escape | Exit |

To choose a destination, run `v3/showcases/act3_eclipse_a/play.sh --capture-dir /absolute/path`.
Stills omit the live HUD and keep the two limb predictions in the deflection view.

The sequence maps 302 seconds of historical totality onto the interval from
second to third contact. The Sun stands 44.5° high from the plateau. The solar
disk and deflection vectors are enlarged for legibility. The star field near
the eclipse uses projected catalog positions for bright Hyades members and
nearby Taurus stars, including foreground Aldebaran. The cloud opening and
exposures are staged for the showcase.

- [Project Act 3 art direction](../../../docs/design/ART_V3.md)
- [NASA eclipse path](https://eclipse.gsfc.nasa.gov/SEhistory/SEpath/SE1919May29Tpath.html)
- [SIMBAD astronomical catalogue](https://simbad.cds.unistra.fr/simbad/)
- [Dyson, Eddington and Davidson’s 1920 report](https://academic.oup.com/mnras/article-pdf/80/4/405/3978625/mnras80-0405.pdf)

Rebuild the four GLBs from the repository root with Blender 5.3.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/act3_eclipse_a/tools/build_assets.py
```
