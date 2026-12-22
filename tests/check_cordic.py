import math

worst = [0.0, 0.0]
with open("build/cordic.txt") as results:
    for phase in range(65536):
        angle = math.tau * phase / 65536
        c, s = map(int, next(results).split())
        for i, (value, ideal) in enumerate(((c, math.cos(angle)), (s, math.sin(angle)))):
            error = abs(value - ideal * 16384)
            worst[i] = max(worst[i], error)
            if error > 1.25:
                raise ValueError((phase, i, value, ideal, error))
    if results.read():
        raise ValueError("extra outputs")
print(f"65536 phases passed. Peak errors in LSB: cos {worst[0]:.5f}, sin {worst[1]:.5f}")
