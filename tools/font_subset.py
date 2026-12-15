"""Produce variable CJK font subsets from locally installed OFL-licensed Noto SC fonts."""
import argparse
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("fonts", type=Path, help="folder with NotoSansSC-VF.ttf and NotoSerifSC-VF.ttf")
args = parser.parse_args()
out = root/"assets"/"sky"/"interface"/"fonts"
chars = set(range(32, 127)) | set(range(0x3000, 0x3040)) | set(range(0xff01, 0xff60))
for directory in ("ui", "core", "data", "scenes", "resources"):
    for path in (root/directory).rglob("*"):
        if path.suffix not in {".gd", ".tres", ".tscn"} or "hgw" in path.as_posix():
            continue
        chars.update(map(ord, path.read_text(encoding="utf-8-sig")))
for kind in ["Sans", "Serif"]:
    font = TTFont(args.fonts/("Noto"+kind+"SC-VF.ttf"))
    if "Open Font License" not in font["name"].getDebugName(13):
        raise ValueError("Expected OFL version of Noto SC")
    options = subset.Options()
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.hinting = True
    smaller = subset.Subsetter(options=options)
    smaller.populate(unicodes=chars)
    smaller.subset(font)
    for record in font["name"].names:
        if record.nameID in (1,3,4,6,16,21):
            value = "A-Joke UI "+kind
            if record.nameID in (6,3): value = value.replace(" ","")
            record.string = value.encode(record.getEncoding())
    font.save(out/("A-Joke-"+kind+".ttf"))
    print(kind,len(font.getBestCmap()))
