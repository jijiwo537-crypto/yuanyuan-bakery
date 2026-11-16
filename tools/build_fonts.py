"""Builds the display fonts used for reward lettering and the baking game.

Sources (all SIL Open Font License, from github.com/google/fonts, folder ofl/):
  fredoka/Fredoka[wdth,wght].ttf            -> assets/fonts/Fredoka-Bold.ttf
  chirongoroundtc/ChironGoRoundTC[wght].ttf -> assets/fonts/ChironGoRoundTC-Heavy.ttf

The Chinese face is 51 MB as published, so it is cut down to the characters the
game actually shows (every character found in scripts/, data/ and scenes/) and
pinned to one heavy weight. Run again after adding new Chinese text; anything
missing meanwhile falls back to Noto Sans TC.

  pip install fonttools
  python3 tools/build_fonts.py <folder with the two source fonts>
"""
import glob, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter, Options
from fontTools.varLib.instancer import instantiateVariableFont

root = Path(__file__).resolve().parents[1]
src = Path(sys.argv[1])
out = root/'assets/fonts'

def game_text():
    chars = set()
    for pattern in ['scripts/*.gd','data/*.json','scenes/*.tscn']:
        for f in glob.glob(str(root/pattern)):
            chars |= set(Path(f).read_text(encoding='utf-8'))
    chars |= set('0123456789+-×xX!?.,:%/ ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz')
    return ''.join(sorted(c for c in chars if c >= ' '))

def build(source, target, axes, text=None):
    font = TTFont(src/source)
    if text:
        opts = Options()
        opts.layout_features = ['*']
        opts.name_IDs = ['*']
        opts.notdef_outline = True
        sub = Subsetter(opts)
        sub.populate(text=text)
        sub.subset(font)
    instantiateVariableFont(font, axes, inplace=True)
    font.save(out/target)
    print(target, (out/target).stat().st_size//1024, 'KB', len(font.getBestCmap()), 'characters')

build('Fredoka.ttf', 'Fredoka-Bold.ttf', {'wght':700,'wdth':100})
build('ChironGoRoundTC.ttf', 'ChironGoRoundTC-Heavy.ttf', {'wght':800}, game_text())
