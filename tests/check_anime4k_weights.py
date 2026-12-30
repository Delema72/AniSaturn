"""Portable assertion that the Metal convolution bank preserves the upstream model."""
import re
from pathlib import Path
root = Path(__file__).resolve().parents[1]
src = (root / "tests/fixtures/Anime4K_Upscale_Denoise_CNN_x2_S.glsl").read_text()
metal = (root / "src/Releases/AniAnime4K.metal").read_text()
stages = src.split("//!DESC")[1:5]
translated = re.split(r"kernel void neural_conv_\d+", metal)[1:]
assert len(stages) == len(translated) == 4
for i, (glsl, msl) in enumerate(zip(stages, translated), 1):
    g = re.findall(r"mat4\(([^)]+)\) \* go_(\d)\((-?\d+)\.0, (-?\d+)\.0\)", glsl)
    m = re.findall(r"float4x4\((.*?)\) \* (.*?);", msl)
    assert len(g) == len(m) == (9 if i == 1 else 18)
    for (coeff, sign, x, y), (matrix, expr) in zip(g, m):
        floats = re.findall(r"float4\(([^)]+)\)", matrix + ")")
        assert [float(n) for n in coeff.split(",")] == [float(n) for v in floats for n in v.split(",")]
        tap = f"tap(src, p, int2({x}, {y}))"
        expected = tap if i == 1 else f"max({'-' if sign == '1' else ''}{tap}, float4(0.0))"
        assert expr == expected, (expr, expected)
    bias = re.search(r"result \+= vec4\(([^)]+)\);", glsl).group(1)
    actual = re.search(r"float4 result = float4\(([^)]+)\);", msl).group(1)
    assert [float(n) for n in bias.split(",")] == [float(n) for n in actual.split(",")]
    print(f"PASS conv {i}: {len(g)} matrices, bias, signed activation, tap coordinates")
assert "values[(p.y % 2) * 2 + p.x % 2]" in metal
assert "original.sample(linearSampler, uv).rgb + r" in metal
print("PASS pixel shuffle ×2 and learned residual")
