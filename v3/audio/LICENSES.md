# Cinema audio

All 17 stereo PCM stems in `stems/`, including the original cello and
felt-piano composition in `theme.wav`, are dedicated to the public domain
under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
The waveforms are generated from seeded noise and oscillators. They use no
recordings, samples or third-party music. Rebuild them with
`~/.local/bin/python3 v3/audio/synthesize.py`.

## Scene cues

Add `soundscape_director.gd` as a node and call `play_act(1)` through
`play_act(5)` on entry. The stereo stems place weather outside the room,
instruments near the seat, and the audience across the hall. Crossfades
preserve shared sounds and begin from the current mix on interruption.

- In Act 3, call `cue(&"storm_cleared")` for the morning time cut, then
  `cue(&"c2")` and `cue(&"c3")` at second and third contact. The brass tick
  continues over both contacts. The storm stays gone at third contact.
- In Act 4, call `cue(&"write")`, `cue(&"measure")` and
  `cue(&"telegram")` with the corresponding bench actions.
- In Act 5, call `cue(&"wait")` for the held silence and
  `cue(&"release")` for the closing musical transition after the proceedings.
