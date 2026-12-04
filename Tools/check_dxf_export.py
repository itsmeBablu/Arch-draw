#!/usr/bin/env python3
"""Independently audit generated door DXFs with optional ezdxf.

Generate examples using GenerateDXFChecks.swift (see NEXT_STEPS.md), then run
    python3 Tools/check_dxf_export.py /tmp/smartbau-dxf-cases
"""
import json
import math
import sys
from pathlib import Path

import ezdxf


def close(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1]) < 1e-6


def verify(path: Path):
    fixtures = json.loads((path / "fixtures.json").read_text())
    assert len(fixtures) == 16
    for fixture in fixtures:
        doc = ezdxf.readfile(path / fixture["file"])
        audit = doc.audit()
        assert not audit.errors and not audit.fixes, (fixture["file"], audit.errors, audit.fixes)
        assert doc.header["$INSUNITS"] == 6
        model = doc.modelspace()
        arcs = list(model.query('ARC[layer=="DOORS"]'))
        door_lines = list(model.query('LINE[layer=="DOORS"]'))
        assert len(arcs) == 1 and len(door_lines) == 2, fixture["file"]
        start, end = fixture["start"], fixture["end"]
        dx, dy = end[0] - start[0], end[1] - start[1]
        length = math.hypot(dx, dy)
        ux, uy = dx / length, dy / length
        sign = 1 if fixture["hinge"] == "start" else -1
        side = 1 if fixture["swing"] == "left" else -1
        offset = fixture["offset"] - sign * fixture["width"] / 2
        hinge = (start[0] + ux * offset, start[1] + uy * offset)
        closed = (hinge[0] + sign * ux * fixture["width"], hinge[1] + sign * uy * fixture["width"])
        opened = (hinge[0] - side * uy * fixture["width"], hinge[1] + side * ux * fixture["width"])
        arc = arcs[0]
        assert close(arc.dxf.center, hinge), fixture["file"]
        assert abs(arc.dxf.radius - fixture["width"]) < 1e-8
        assert abs((arc.dxf.end_angle - arc.dxf.start_angle) % 360 - 90) < 1e-6
        ends = (arc.start_point, arc.end_point)
        assert all(any(close(candidate, target) for candidate in ends) for target in (closed, opened)), fixture["file"]
        assert any(close(line.dxf.start, hinge) and close(line.dxf.end, opened) for line in door_lines), fixture["file"]
    print(f"Validated {len(fixtures)} DXFs: units, audits, door arcs, leaves, hinges, swings and rotations")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
