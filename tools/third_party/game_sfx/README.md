# game-sfx renderer

`sfx.py` and `doctor.py` are unmodified copies from
[GhazaGG/Game-Sound-Effect-for-Claude](https://github.com/GhazaGG/Game-Sound-Effect-for-Claude)
at commit `0f287ed`, under the MIT license in [LICENSE](LICENSE). `sfx.py` renders a JSON
sound patch to a WAV and `doctor.py` measures the result. `tools/make_sfx.py` and
`tools/make_ambience.py` call them to render the patches in `audio/patches/`.
