"""Validate the executable's paired nominal experiment artifacts (stdlib only)."""

import csv
import math
from pathlib import Path
import sys
import xml.etree.ElementTree as ET


folder = Path(sys.argv[1])
with (folder / "mk64_nominal.csv").open(newline="", encoding="utf-8") as source:
    reader = csv.DictReader(source)
    assert reader.fieldnames == ["time_s", "x_m", "y_m"]
    rows = [{key: float(value) for key, value in row.items()} for row in reader]
assert len(rows) == 51, "The nominal experiment must include all 51 samples"
for index, row in enumerate(rows):
    assert all(math.isfinite(value) for value in row.values())
    assert math.isclose(row["time_s"], index / 10, abs_tol=1e-12)
    # Independent closed-form oracle: from rest at a constant 7 m/s^2.
    assert math.isclose(row["x_m"], 3.5 * row["time_s"] ** 2, abs_tol=1e-9)
    assert row["y_m"] == 0

root = ET.parse(folder / "mk64_nominal.svg").getroot()
ns = {"s": "http://www.w3.org/2000/svg"}
assert root.attrib["viewBox"] == "0 0 640 360"
path = root.find("s:polyline", ns)
assert path is not None
points = [tuple(map(float, item.split(","))) for item in path.attrib["points"].split()]
assert len(points) == len(rows), "SVG and CSV sample counts must match"
for row, (x, y) in zip(rows, points):
    assert 72 < x < 608 and 48 < y < 298, "Every sample must fit inside the axes"
    # Recover physical distance from the plot's known 0..87.5 m domain.
    assert math.isclose((x - 88) * 87.5 / 504, row["x_m"], abs_tol=1e-9)
    assert math.isclose(y, 172, abs_tol=1e-12)
labels = " ".join(root.itertext())
assert "x (m)" in labels and "y (m)" in labels
assert "model only" in labels and "Independent axis scales" in labels
print("Paired trajectory artifacts passed: 51 samples, analytic oracle, bounded SVG geometry.")
