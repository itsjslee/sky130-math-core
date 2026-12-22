"""Attach SKY130 bare probe pads to the four-sided math_core hard macro."""
import csv
import re
import sys
from pathlib import Path
import klayout.db as db

run = Path(sys.argv[1])
out = run / 'probe'
out.mkdir(exist_ok=True)
layout = db.Layout()
layout.read(str(run/'final/gds/math_core.gds'))
core = layout.top_cell()
layout.read(str(Path.home()/'.ciel/sky130A/libs.ref/sky130_fd_io/gds/sky130_ef_io__bare_pad.gds'))
pad = layout.cell('sky130_ef_io__bare_pad')
assert pad and layout.dbu == .001, layout.dbu
print('pad',pad.dbbox())
# Replace the generic PAD label with each net name at top level.
pad.shapes(layout.layer(72,5)).clear()
die = layout.create_cell('math_probe')
center = 600000
cx, cy = 345085,350445
die.insert(db.CellInstArray(core.cell_index(),db.Trans(center-cx,center-cy)))
def layer(n):
    return layout.layer(n+67,20)
def box(n,p,r):
    die.shapes(layer(n)).insert(db.Box(p.x-r,p.y-r,p.x+r,p.y+r))
def route(n,pts,w):
    die.shapes(layer(n)).insert(db.Path(pts,w))
def via(n,p):
    die.shapes(layout.layer(n+67,44)).insert(db.Box(p.x-100,p.y-100,p.x+100,p.y+100))

lef=(run/'final/lef/math_core.lef').read_text()
assert 'SIZE 690.170 BY 700.890' in lef
pins={s:[] for s in 'NESW'}
power={}
for text in lef.split('  PIN ')[1:]:
    name=text.split()[0]
    rects=re.findall(r'LAYER met(\d) ;\s+RECT ([.\d ]+) ;',text.split('  END '+name)[0])
    for m,coords in rects:
        x,y,u,v=[round(float(t)*1000) for t in coords.split()]
        a,b=(x+u)//2-cx,(y+v)//2-cy
        if name in ('VGND','VPWR'):
            power.setdefault((int(m),name),[]).append(a if m=='4' else b)
        elif m=='2':
            pins['N' if b>0 else 'S'].append((a,name))
        else:
            assert m=='3'
            pins['E' if a>0 else 'W'].append((b,name))
records=[]
for side in 'NESW':
    vertical=side in 'NS'
    sign=1 if side in 'NE' else -1
    edge=cy if vertical else cx
    def pt(t,r):
        x,y=(t,sign*r) if vertical else (sign*r,t)
        return db.Point(center+x,center+y)
    assert len(pins[side])==10, pins
    order=[(None,'VPWR')]+sorted(pins[side])+[(None,'VGND')]
    for index,(t,name) in enumerate(order):
        target=(2*index-11)*42000
        pos=pt(target,540000)
        transform=db.Trans('NWSE'.index(side),False,pos.x,pos.y)*db.Trans(-30000,-35000)
        die.insert(db.CellInstArray(pad.cell_index(),transform))
        if t is None:
            m=4 if vertical else 5
            t=(min if index==0 else max)(power[m,name])
            root=pt(t,edge-18000)
            route(m,[root,pt(t,edge+22000),pt(target,edge+22000),pt(target,504000)],1600)
        else:
            m=2 if vertical else 3
            w=280 if vertical else 600
            root=pt(t,edge-w//2)
            route(m,[root,pt(t,edge+4000)],w)
            bend=edge+18000
            tip=pt(target,490000)
            route(m,[pt(t,edge+3000),pt(t,bend),pt(target,bend),pt(target,490500)],1000)
            if m==2:
                via(2,tip)
                box(3,tip,500)
            via(3,tip)
            route(4,[pt(target,489500),pt(target,504000)],1200)
        for purpose in (5,16):
            shapes=die.shapes(layout.layer(72,purpose))
            if purpose==5:
                shapes.insert(db.Text(name,db.Trans(pos)))
            else:
                shapes.insert(db.Box(pos.x-25000,pos.y-25000,pos.x+25000,pos.y+25000))
        records.append((side,name,pos.x,pos.y,m,root.x,root.y))
with (out/'pads.csv').open('w') as f:
    writer=csv.writer(f)
    writer.writerow('side net x_nm y_nm core_metal core_x_nm core_y_nm'.split())
    writer.writerows(records)
die.shapes(layout.layer(235,4)).insert(db.Box(0,0,1200000,1200000))
die.write(str(out/'math_probe.gds'))
