"""Read final LibreLane metrics and OpenSTA activity reports."""
from pathlib import Path
import json
import sys

cases = [('cordic', sys.argv[1], [17]), ('cordic_pipe', sys.argv[2], [1, 17])]
if len(sys.argv) == 4:
    cases[1][2].append(0)
    cases.append(('cordic_gated', sys.argv[3], [1, 17, 0]))
for top, run, strides in cases:
    metrics = json.loads((Path('runs')/run/'final/metrics.json').read_text())
    print(top, run)
    for key in ('design__die__area', 'design__instance__area__stdcell',
                'timing__setup__ws', 'timing__hold__ws', 'magic__drc_error__count',
                'klayout__drc_error__count', 'design__lvs_error__count',
                'design__max_fanout_violation__count', 'design__max_cap_violation__count',
                'design__max_slew_violation__count', 'antenna__violating__nets'):
        print(key, metrics[key])
    for stride in strides:
        lines = Path(f'build/{top}-{stride}.power').read_text().splitlines()
        pins = int(next(line for line in lines if line.startswith('Annotated ')).split()[1])
        if pins < 1000 or any(line.startswith('Error') for line in lines):
            raise ValueError('Check cell activity annotation and STA log')
        mw = float(next(line for line in lines if line.startswith('Total ')).split()[4])*1000
        if not stride:
            print(f'{pins} pins, idle: {mw:.5f} mW')
            continue
        print(f'{pins} pins, {stride} cycles/pair: {mw:.5f} mW, {mw*stride*33.333:.3f} pJ/pair')
