import json
from pathlib import Path


def main():
    root = Path(__file__).resolve().parents[1]
    source = root / 'build/mipi_tux/pads.vcd'
    ids = {}
    events = {name: [] for name in ('D0_HS', 'D1_HS', 'CLK_HS_PAD')}
    time = 0
    first = None
    scale = None
    scale_next = False
    with source.open() as f:
        for line in f:
            line = line.strip()
            if line == '$timescale':
                scale_next = True
            elif scale_next:
                scale = line
                scale_next = False
            elif line.startswith('$var'):
                fields = line.split()
                if fields[4] in events:
                    ids[fields[3]] = fields[4]
            elif line.startswith('#'):
                time = int(line[1:])
                if first is not None and time > first + 320_000_000:
                    break
            elif line.startswith('b'):
                bits, identity = line[1:].split()
                if identity in ids:
                    bits = bits.zfill(2) if bits[0] in '01' else bits.rjust(2, bits[0])
                    name = ids[identity]
                    events[name].append((time, bits))
                    if name == 'D0_HS' and first is None and set(bits) <= {'0', '1'}:
                        first = time
    if scale != '1fs' or first is None:
        raise RuntimeError('No se encontró actividad HS con escala de tiempo esperada')
    begin, end = first + 130_000_000, first + 290_000_000
    width, left, right = 1200, 140, 1160

    def xpos(t):
        return left + (t - begin) * (right - left) / (end - begin)

    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="520" viewBox="0 0 1200 520">',
           '<rect width="1200" height="520" fill="white"/>',
           '<g font-family="Arial" fill="#263746">',
           '<text x="25" y="32" font-size="22">Salidas D-PHY — extraídas de pads.vcd</text>',
           f'<text x="25" y="58" font-size="15">Ventana: {begin/1e6:.3f} a {end/1e6:.3f} ns de simulación; sin reconstrucción desde ROM.</text>']
    for n in range(17):
        x = left + n * (right-left)/16
        svg += [f'<path d="M{x:.2f} 80V445" stroke="#e0e5e9"/>',
                f'<text x="{x-7:.2f}" y="470" font-size="12">{n*10}</text>']
    for row, (name, bit, label) in enumerate([
        ('CLK_HS_PAD', 0, 'CLK_P'), ('CLK_HS_PAD', 1, 'CLK_N'),
        ('D0_HS', 0, 'D0_P'), ('D0_HS', 1, 'D0_N'),
        ('D1_HS', 0, 'D1_P'), ('D1_HS', 1, 'D1_N')]):
        center = 105 + row*60
        before = [(t,b) for t,b in events[name] if t <= begin]
        if not before:
            raise RuntimeError('Falta nivel inicial de '+name)
        points = [(begin, before[-1][1])] + [(t,b) for t,b in events[name] if begin < t < end]
        value = points[0][1][bit]

        def ypos(v):
            return center-14 if v=='1' else center+14 if v=='0' else center

        path = f'M{left} {ypos(value)}'
        for t,bits in points[1:]:
            path += f'H{xpos(t):.3f}V{ypos(bits[bit])}'
        path += f'H{right}'
        svg += [f'<text x="25" y="{center+5}" font-size="17">{label}</text>',
                f'<path d="{path}" stroke="#365f7c" stroke-width="1.7" fill="none"/>']
    svg += ['<text x="140" y="500" font-size="15">Tiempo relativo al inicio de la ventana (ns). Niveles digitales del modelo; no voltajes medidos.</text>', '</g></svg>']
    destination = root / 'Docs/FPGBC_ONDAS_SIMULADAS.svg'
    destination.write_text('\n'.join(svg)+'\n')
    (root/'build/mipi_tux/wave-window.json').write_text(json.dumps({'source':'build/mipi_tux/pads.vcd','begin_fs':begin,'end_fs':end,'signals':list(events)},indent=2)+'\n')
    print(destination)


if __name__ == '__main__':
    main()
