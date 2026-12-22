"""Show the testbench's falling-edge snapshots in a standalone HTML file."""
from pathlib import Path
import json

signals = {}
values = {}
rows = []
depth = 0
for line in Path("build/alu_demo.vcd").read_text().splitlines():
    fields = line.split()
    if line.startswith("$scope"):
        depth += 1
    elif line.startswith("$upscope"):
        depth -= 1
    elif depth == 1 and line.startswith("$var"):
        signals[fields[3]] = fields[4]
    elif line.startswith("b"):
        bits, code = fields
        if code in signals:
            values[signals[code]] = "X" if "x" in bits else f"{int(bits[1:],2):08X}"
    elif line.startswith("#") and int(line[1:]) > 0 and int(line[1:]) % 10000 == 0:
        rows.append([values.get(k,"X") for k in ("op","a","b","reference","y")])
# Ignore the initialization event.
rows = rows[-1001:]
assert len(rows)==1001 and all(r[-1]==p[-2] for p,r in zip(rows,rows[1:]))
page = """<!doctype html><meta charset=utf-8><title>RV32 • Simulation</title>
<style>
body{background:#101821;color:#edfaf9;font:16px system-ui;margin:6vw}small,output{color:#63e4bf}
input{width:100%;accent-color:#63e4bf}table{width:100%;border-spacing:3px;font:1.25vw monospace}
td,th{padding:15px 2px;background:#203144;text-align:center}th:first-child{color:#8da9c4}
.active{background:#116653}p{color:#afc4d7}button{background:#294159;color:white;border:none;padding:8px 15px;cursor:pointer}
</style><small>RV32I &nbsp; / &nbsp; ICARUS VERILOG &nbsp; / &nbsp; SIMULATION</small>
<h1>ALU cycle viewer</h1><p>Each column shows one simulated clock cycle. The highlighted result moves to the output one cycle later.</p>
<button onclick="move(-1)">←</button> <button onclick="move(1)">→</button> <output id="pos"></output>
<input type="range" id="slider" min="0" value="0" oninput="draw()"><table id="wave"></table>
<p>Words are hexadecimal. X means the pipeline has yet to fill. Unassigned opcodes return zero. The 10 ns simulation clock is independent of the 30 MHz layout target.</p>
<script>
const data=ROWS,ops={0:'ADD',1:'SLL',2:'SLT',3:'SLTU',4:'XOR',5:'SRL',6:'OR',7:'AND',8:'SUB',13:'SRA'};
slider.max=data.length-7;
function move(n){slider.value=+slider.value+n;draw()}
function draw(){let s=+slider.value;pos.value='  Cycles '+(s+1)+' – '+(s+7);
wave.innerHTML=['Cycle','Operation','A','B','ALU result','Output Y'].map((k,i)=>'<tr><th>'+k+'</th>'+data.slice(s,s+7).map((r,j)=>'<td class="'+(i===4&&j===0||i===5&&j===1?'active':'')+'">'+(i===0?s+j+1:i===1?ops[parseInt(r[0],16)]||'—':r[i-1])+'</td>').join('')+'</tr>').join('')}
draw()</script>"""
Path("build/waves.html").write_text(page.replace("ROWS",json.dumps(rows)))
