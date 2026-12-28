#!/usr/bin/env python3
"""Cuts the four sheets of rune stones into `rune-<class>-<slug>` imagesets.

    python3 scripts/rune_stones_assets.py <folder with warrior.png rogue.png mage.png tank.png>

Nine stones a sheet, three a row, in the order of the class's catalogue below; magenta key,
green for the mage (her stones are violet). Each cell goes through
`ingest_generated_sprite.py`. Prompts and jobs: docs/08_prompts/RUNE_STONES_PROMPTS.md.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

SHEETS = {
    'warrior': 'wrath blade mail endurance frenzy bulwark headsman beast oath',
    'rogue': 'dagger bloodletting evasion smoke shadowstrike riposte venom vanish reaper',
    'mage': 'spark mana barrier mirror flame flow frost meteor time',
    'tank': 'ram stone thorns fortify challenge wall unbreakable bastion earthshatter',
}
INGEST = Path(__file__).with_name('ingest_generated_sprite.py')


def main():
    folder = Path(sys.argv[1])
    with tempfile.TemporaryDirectory() as tmp:
        for role, slugs in SHEETS.items():
            path = folder / f'{role}.png'
            if not path.exists():
                print(f'no sheet for {role}')
                continue
            sheet = Image.open(path).convert('RGB')
            side = sheet.width // 3
            key = '00FF00' if role == 'mage' else 'FF00FF'
            for i, slug in enumerate(slugs.split()):
                x, y = i % 3 * side, i // 3 * side
                cell = Path(tmp) / f'{role}-{slug}.png'
                sheet.crop((x, y, x + side, y + side)).save(cell)
                subprocess.run([sys.executable, INGEST, cell, f'rune-{role}-{slug}', '--pt', '80', '--key', key,
                                '--margin', '6'], check=True, stdout=subprocess.DEVNULL if '-q' in sys.argv else None)


if __name__ == '__main__':
    main()
