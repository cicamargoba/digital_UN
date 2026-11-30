import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--rtl-hex', type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    source = Image.open(args.source).convert('RGBA')
    source.thumbnail((144, 144), Image.Resampling.LANCZOS)
    frame = Image.new('RGB', (144, 144), 'white')
    position = ((144 - source.width) // 2, (144 - source.height) // 2)
    frame.paste(source, position, source)
    words = [(r >> 3) << 11 | (g >> 2) << 5 | (b >> 3) for r, g, b in frame.getdata()]
    pixels = []
    for word in words:
        r, g, b = word >> 11, (word >> 5) & 63, word & 31
        pixels.append(((r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)))
    preview = Image.new('RGB', (144, 144))
    preview.putdata(pixels)
    preview.save(args.output / 'tux_144_rgb565.png')
    preview.resize((720, 720), Image.Resampling.NEAREST).save(args.output / 'tux_720_expected.png')
    payload = ''.join(f'{word:04x}\n' for word in words)
    (args.output / 'tux_144_rgb565.hex').write_text(payload)
    if args.rtl_hex:
        args.rtl_hex.parent.mkdir(parents=True, exist_ok=True)
        args.rtl_hex.write_text(payload)
    (args.output / 'tux_rom_data.js').write_text('window.TUX_ROM=' + json.dumps(words) + ';\n')
    metadata = dict(width=144, height=144, format='RGB565', repeat_x=5, repeat_y=5,
                    image_width=source.width, image_height=source.height, image_position=position,
                    bytes=len(words)*2, estimated_bsram_blocks_1024x16=21,
                    device_bsram_blocks=46,
                    source_sha256=hashlib.sha256(args.source.read_bytes()).hexdigest(),
                    hex_sha256=hashlib.sha256(payload.encode()).hexdigest(),
                    preview_is='Expected image from ROM, NOT reconstructed from RTL outputs')
    (args.output / 'tux_rom_metadata.json').write_text(json.dumps(metadata, indent=2)+'\n')
    assert len(words) == 144*144
    for y in range(720):
        for x in range(720):
            assert preview.getpixel((x//5, y//5)) == pixels[(y//5)*144+x//5]
    print(json.dumps(metadata, indent=2))


if __name__ == '__main__':
    main()
