# Expedition medals

Run `v3/achievements/play_medals.sh` to see six sample medals and six empty seats. The preview leaves the player profile untouched. Opening `scenes/medal_drawer.tscn` directly shows the real profile.

## Act integration

Keep one `milestone_tracker.gd` instance through the journey. Call `begin_run()` when a new expedition starts. Bind the tracker to the drawer before adding the scene to the tree. Add `milestone_toast.gd` as a CanvasLayer in the active scene and bind it to the same tracker. Each new saved medal emits `unlocked(id)`. The toast uses the current Godot locale and `localized(id)` provides the full title, description and date.

| Completed act event | Tracker call |
| --- | --- |
| Apply the 43″ residual on the Cambridge orrery | `unlock("mercury_43")` |
| Observe bent light inside the enclosed box | `unlock("falling_light")` |
| Sign the Tribunal declaration | `unlock("conscience_of_1918")` |
| Split the expedition routes at Madeira | `unlock("two_ships_one_shadow")` |
| Assess the exposure in the late cloud thinning | `record_plate(number, measurable, late_cloud_rift)` |
| Reach third contact | `record_totality(seconds_experienced, skipped)` |
| Finish the expedition and submit the readings | `record_expedition(all_cloud_seed, reading_count)` |
| Commit a Darkroom reading | `record_micrometer(calibrated, signed_error_in_ticks)` |
| Inspect a Sobral crate, then set the astrograph weight | `inspect_sobral_crate(4)` or `inspect_sobral_crate(13)`, then `commit_astro_weight()` |
| Open Kit's October letter | `unlock("kit_returns")` |
| Project a Burlington House result slide | `project_slide("principe")` for 1.61″ or `project_slide("sobral_4in")` for 1.98″ |
| Complete an act | `finish_act(act_number)` for acts 1 through 5 in order |

The game owns these act callbacks and any restoration of partial act events after a checkpoint. The tracker persists earned medals in `user://epic_v3_milestones.json`. Include `v3/achievements/data/milestones.json` in the export filter when packaging the module.

## Steamworks

Register the catalog IDs as Steam achievement API names. Once the host's GodotSteam stats are ready, pass `steam_bridge.gd.new(steam_singleton)` to the tracker constructor alongside its save path. In offline and headless play only the local file is used.

## Historical anchors

The drawer and inscriptions are fictional souvenirs. The dates place the playable beats alongside the historical expedition. Plate 16 and the all-cloud result are gameplay outcomes drawn from the [Príncipe account](https://archives.trin.cam.ac.uk/index.php/account-of-an-expedition-to-principe). The [published eclipse report](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf) identifies W and X as the useful Príncipe plates. The Tribunal date follows the [1918 appeal record](https://www.royalobservatorygreenwich.org/articles.php?article=1289). The final projector beat uses the [joint meeting of 6 November 1919](https://catalogues.royalsociety.org/CalmView/Record.aspx?id=CMB%2F109%2F2&src=CalmView.Catalog).
