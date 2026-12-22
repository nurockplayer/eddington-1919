"""Fetch only the CC0 source data used by the two expedition portraits."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from subprocess import run
from hashlib import sha256
from zipfile import ZipFile

ROOT = Path("build/hero/src")
REV = "c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44"
REPO = "Upliner/CharMorph-Vitruvian"
SHAPE = """Gender_Male Jaw_Definition Jaw_Width Jaw_Mandible Cheeks_BoneDefinition
Cheeks_BuccalFat Chin_Width Chin_Portrusion Chin_ChinCleft Face_FrontalBone_BrowRidge
Nose_BridgeProminence Nose_Tip_Potrusion Mouth_Lips_Height Mouth_Lips_Length
Neck_Girth Eyes_Size Eyes_EyebrowsAngle Eyes_Eyelid_hooded Eyes_UpperLidOpenness
Generic_Assymetry BodyType_MesoMorph""".split()
ACT = """Eyes_Closed_Max Eyes_Squint Mouth_Large_Opened ow_08 Smile_Lips_Closed_Left
Smile_Lips_Closed_Right Cheeks_Raised_Left Cheeks_Raised_Right Eyebrows_InnerBrow_Raised_Left
Eyebrows_InnerBrow_Raised_Right Eyebrows_Raised_Left Eyebrows_Frown_Left
Eyebrows_Frown_Right Sad Thinking Jaw_Lower aa_02""".split()
TEX = """Light_Skin_Color.1001 Skin_Height.1001 Skin_Roughness.1001 Iris_Color.1007
Sclera_Color.1005 Mouth_Color.1008""".split()


def fetch(path):
    dst = ROOT / Path(path).name
    domain = (
        "media.githubusercontent.com/media"
        if path.endswith(".blend")
        else "raw.githubusercontent.com"
    )
    url = f"https://{domain}/{REPO}/{REV}/{path}"
    if not dst.exists():
        run(
            [
                "curl",
                "--fail",
                "--silent",
                "--show-error",
                "--location",
                "--retry",
                "3",
                "--max-time",
                "120",
                url,
                "-o",
                str(dst) + ".part",
            ],
            check=True,
        )
        Path(str(dst) + ".part").replace(dst)
    if dst.suffix == ".npz":
        with ZipFile(dst) as z:
            assert not z.testzip()
    if dst.suffix == ".blend":
        assert (
            sha256(dst.read_bytes()).hexdigest()
            == "7e9581c30b48f1409dfeec4a5ec0736014318fc8825ca6d4728f2b543bb02126"
        )
    if dst.suffix == ".exr":
        with dst.open("rb") as f:
            assert f.read(4) == b"v/1\x01"
    print(dst.name, dst.stat().st_size, flush=True)


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    files = [
        "config.yaml",
        "README.md",
        "char.blend",
        "hairstyles/mind_eyebrows_11_Default.npz",
        "hairstyles/Combover_zoro_d.npz",
    ]
    files += [f"morphs/L2/{key}.npz" for key in SHAPE]
    files += [f"morphs/L3/{key}.npz" for key in ACT]
    files += [f"textures/4K/{key}.exr" for key in TEX]
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch, files))
