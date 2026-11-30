import hashlib
import json
from pathlib import Path

from PIL import Image


def main():
    root = Path(__file__).resolve().parents[1]
    capture = root / 'build/mipi_tux/pads_rgb_words.hex'
    log = root / 'build/mipi_tux/capture.log'
    text = log.read_text()
    if 'RESTORE_CAPTURE_PASS: 777600 palabras desde D0/D1/CLK' not in text or 'FATAL' in text:
        raise RuntimeError('Captura incompleta o fallida; no se genera restored.png')
    words = capture.read_text().splitlines()
    if len(words) != 777600:
        raise RuntimeError('Cantidad de palabras incorrecta')
    data = bytearray()
    for word in words:
        if len(word) != 4 or any(c not in '0123456789abcdefABCDEF' for c in word):
            raise RuntimeError('Palabra desconocida o inválida en pads')
        value = int(word, 16)
        data.extend((value & 255, value >> 8))
    image = Image.frombytes('RGB', (720, 720), bytes(data))
    for y in range(720):
        for x in range(720):
            if image.getpixel((x, y)) != image.getpixel((x - x % 5, y - y % 5)):
                raise RuntimeError(f'Repetición 5x5 inválida en {x},{y}')
    destination = root / 'images/restored.png'
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination)
    report = {'source': 'build/mipi_tux/pads_rgb_words.hex',
              'receiver': 'D0_HS/D1_HS muestreados con CLK_HS_PAD; CRC verificado en testbench',
              'rgb_bytes': len(data), 'words': len(words), 'width': 720, 'height': 720,
              'repeat_5x5_verified': True,
              'capture_sha256': hashlib.sha256(capture.read_bytes()).hexdigest(),
              'png_sha256': hashlib.sha256(destination.read_bytes()).hexdigest(),
              'output': 'images/restored.png', 'rom_read_by_decoder': False}
    (root / 'build/mipi_tux/restored-receipt.json').write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
