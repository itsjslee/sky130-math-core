"""Local browser UI backed by an Icarus simulation of the actual math_core RTL."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WEB = Path(__file__).resolve().parent
LIB = Path(os.environ.get("SKY_VERILOG", Path.home() / ".ciel/sky130A/libs.ref/sky130_fd_sc_hd/verilog"))
ALLOWED = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9}


def simulate(commands):
    if not isinstance(commands, list) or len(commands) > 128:
        raise ValueError("Provide at most 128 commands")
    steps = []
    for item in commands:
        if not isinstance(item, dict):
            raise ValueError("Each command must be an object")
        cmd = item.get("cmd")
        din = item.get("din", 0)
        if type(cmd) is not int or cmd not in ALLOWED or type(din) is not int or not 0 <= din <= 65535:
            raise ValueError("cmd must be 0–9 and din must be a 16-bit integer")
        steps.append((cmd, din))
    if not steps:
        raise ValueError("Add at least one command")
    if not (LIB / "sky130_fd_sc_hd.v").exists():
        raise RuntimeError(f"SKY130 simulation library missing: {LIB}")
    body = ["`timescale 1ns/1ps", "module tb;", "reg clk=0,rst=1; reg [3:0] cmd=0; reg [15:0] din=0;", "wire [15:0] dout; wire busy,valid;", "math_core dut(.*);", "initial begin", "#5 clk=1; #1; #4 clk=0; rst=0;"]
    for cycle, (cmd, din) in enumerate(steps + [(0, 0)] * 20):
        body.append(f"cmd=4'd{cmd}; din=16'd{din}; #5 clk=1; #1 $display(\"TRACE {cycle} %d %d %h\",busy,valid,dout); #4 clk=0;")
    body += ["$finish; end", "endmodule"]
    with tempfile.TemporaryDirectory(prefix="math-core-ui-") as tmp:
        tb = Path(tmp) / "tb.sv"
        binary = Path(tmp) / "sim"
        tb.write_text("\n".join(body))
        sources = sorted((ROOT / "rtl").glob("*.v"))
        compile_cmd = ["iverilog", "-g2012", "-DFUNCTIONAL", "-DUNIT_DELAY=", "-s", "tb", "-o", str(binary), *map(str, sources), str(tb), str(LIB / "primitives.v"), str(LIB / "sky130_fd_sc_hd.v")]
        result = subprocess.run(compile_cmd, capture_output=True, text=True, timeout=30)
        if result.returncode:
            raise RuntimeError(result.stderr[-2000:])
        result = subprocess.run(["vvp", str(binary)], capture_output=True, text=True, timeout=30)
        if result.returncode:
            raise RuntimeError(result.stderr[-2000:])
    trace = []
    for line in result.stdout.splitlines():
        match = re.fullmatch(r"TRACE (\d+) ([01]) ([01]) ([0-9a-fA-FxXzZ]+)", line)
        if match:
            cycle, busy, valid, dout = match.groups()
            trace.append({"cycle": int(cycle), "cmd": (steps + [(0, 0)] * 20)[int(cycle)][0], "din": (steps + [(0, 0)] * 20)[int(cycle)][1], "busy": int(busy), "valid": int(valid), "dout": dout.upper()})
    if len(trace) != len(steps) + 20:
        raise RuntimeError("Simulation produced an incomplete trace")
    return trace


def simulate_cpu(words, cycles):
    if not isinstance(words, list) or not 1 <= len(words) <= 64 or any(type(w) is not int or not 0 <= w <= 0xffffffff for w in words):
        raise ValueError("Program must contain 1–64 unsigned 32-bit words")
    if type(cycles) is not int or not 1 <= cycles <= 256:
        raise ValueError("Cycles must be 1–256")
    if not (LIB / "sky130_fd_sc_hd.v").exists():
        raise RuntimeError(f"SKY130 simulation library missing: {LIB}")
    body = ["`timescale 1ns/1ps", "module tb;", "reg clk=0,rst=1,prog_we=0; reg [5:0] prog_addr=0; reg [31:0] prog_data=0;", "wire [31:0] pc; wire halted,math_busy,math_valid; wire [15:0] math_low,math_high;", "math_soc dut(.*);", "integer j; initial begin"]
    for addr, word in enumerate(words):
        body.append(f"prog_we=1; prog_addr=6'd{addr}; prog_data=32'h{word:08x}; #5 clk=1; #5 clk=0;")
    body += ["prog_we=0; #5 clk=1; #5 clk=0; rst=0;", f"for(j=0;j<{cycles};j=j+1) begin", "#1 $write(\"TRACE %0d %h %h %d %d %d %h\",j,dut.pc,dut.insn,dut.halted,dut.math_busy,dut.math_valid,dut.math_low);", "for(integer k=0;k<32;k=k+1) $write(\" %h\",dut.regs[k]);", "$write(\"\\n\"); #4 clk=1; #5 clk=0; end", "$finish; end endmodule"]
    with tempfile.TemporaryDirectory(prefix="math-cpu-ui-") as tmp:
        tb = Path(tmp) / "tb.sv"
        binary = Path(tmp) / "sim"
        tb.write_text("\n".join(body))
        sources = sorted((ROOT / "rtl").glob("*.v"))
        compile_cmd = ["iverilog", "-g2012", "-DFUNCTIONAL", "-DUNIT_DELAY=", "-s", "tb", "-o", str(binary), *map(str, sources), str(tb), str(LIB / "primitives.v"), str(LIB / "sky130_fd_sc_hd.v")]
        result = subprocess.run(compile_cmd, capture_output=True, text=True, timeout=30)
        if result.returncode:
            raise RuntimeError(result.stderr[-2000:])
        result = subprocess.run(["vvp", str(binary)], capture_output=True, text=True, timeout=30)
        if result.returncode:
            raise RuntimeError(result.stderr[-2000:])
    trace = []
    for line in result.stdout.splitlines():
        if line.startswith("TRACE "):
            fields = line.split()
            if len(fields) != 40:
                raise RuntimeError("Incomplete CPU trace")
            trace.append({"cycle": int(fields[1]), "pc": fields[2].upper(), "instruction": fields[3].upper(), "halted": int(fields[4]), "busy": int(fields[5]), "valid": int(fields[6]), "math_low": fields[7].upper(), "regs": [x.upper() for x in fields[8:]]})
    if len(trace) != cycles:
        raise RuntimeError("Simulation produced an incomplete CPU trace")
    return trace


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        paths = {"/": WEB / "index.html", "/app.js": WEB / "app.js", "/style.css": WEB / "style.css", "/die.png": ROOT / "docs/die.png"}
        file = paths.get(self.path)
        if file is None or not file.is_file():
            self.send_error(404)
            return
        data = file.read_bytes()
        mime = "image/png" if file.suffix == ".png" else "text/javascript" if file.suffix == ".js" else "text/css" if file.suffix == ".css" else "text/html"
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if self.path not in ("/api/simulate", "/api/cpu"):
            self.send_error(404)
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length < 1 or length > 32768:
                raise ValueError("Request too large or empty")
            payload = json.loads(self.rfile.read(length))
            result = {"trace": simulate(payload["commands"])} if self.path == "/api/simulate" else {"trace": simulate_cpu(payload["words"], payload.get("cycles", 40))}
            status = 200
        except (ValueError, KeyError, TypeError, RuntimeError, subprocess.TimeoutExpired) as exc:
            result = {"error": str(exc)}
            status = 400
        data = json.dumps(result).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    host, port = "127.0.0.1", int(os.environ.get("MATH_UI_PORT", "8765"))
    print(f"Math Core Explorer: http://{host}:{port}", flush=True)
    ThreadingHTTPServer((host, port), Handler).serve_forever()
