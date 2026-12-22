"""Extract M2-M5 connectivity from the assembled GDS and probe all endpoints."""
import csv
import sys
from pathlib import Path
import klayout.db as db

out=Path(sys.argv[1])/'probe'
layout=db.Layout()
layout.read(str(out/'math_probe.gds'))
top=layout.top_cell()
extract=db.LayoutToNetlist(db.RecursiveShapeIterator(layout,top,[]))
metal={}
for i in range(2,6):
    metal[i]=extract.make_layer(layout.layer(67+i,20),f'M{i}')
    extract.connect(metal[i])
    if i>2:
        via=extract.make_layer(layout.layer(66+i,44),f'V{i-1}')
        extract.connect(metal[i-1],via)
        extract.connect(via,metal[i])
extract.extract_netlist()
nets={}
pads=list(csv.DictReader((out/'pads.csv').open()))
assert len(pads)==48
for row in pads:
    def probe(m,x,y):
        n=extract.probe_net(metal[int(m)],db.Point(int(x),int(y)))
        assert n is not None,row
        return n.cluster_id
    name=row['net']
    pad_net=probe(5,row['x_nm'],row['y_nm'])
    core_net=probe(row['core_metal'],row['core_x_nm'],row['core_y_nm'])
    assert pad_net==core_net,(row,pad_net,core_net)
    assert nets.setdefault(name,pad_net)==pad_net,(name,row)
assert len(nets)==len(set(nets.values()))==42,nets
print('Connected 48 pads on 42 distinct M2-M5 nets including VPWR and VGND')
