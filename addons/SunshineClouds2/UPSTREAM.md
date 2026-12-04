# SunshineClouds2

Runtime compositor and required shaders and textures from [Bonkahe/SunshineClouds2, a73a80b08fb37b255f8f10d49debd71e5541bd70](https://github.com/Bonkahe/SunshineClouds2/tree/a73a80b08fb37b255f8f10d49debd71e5541bd70), including the Godot 4.7 camera fix. See [LICENSE](LICENSE).

Act 3 drives the effect directly. The editor dock, demo scenes and autonomous driver are outside this runtime subset. Local changes make initialization lazy, add a density floor within the cloud layers, and bypass history reads when accumulation is disabled.
