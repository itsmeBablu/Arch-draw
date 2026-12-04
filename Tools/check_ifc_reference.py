"""Validate the independently generated hosted-door IFC reference fixture.

Optional development tool: requires IfcOpenShell with geometry support. It does
not exercise a SmartBAU IFC exporter, which has not been implemented yet.
"""
from pathlib import Path

import ifcopenshell
import ifcopenshell.geom
import ifcopenshell.util.shape
import ifcopenshell.validate

path = Path(__file__).resolve().parents[1] / "Tests/Fixtures/IFC4HostedDoor.ifc"
model = ifcopenshell.open(str(path))
logger = ifcopenshell.validate.json_logger()
ifcopenshell.validate.validate(model, logger)
if logger.statements:
    raise SystemExit(f"IFC schema validation reported: {logger.statements}")
assert model.schema == "IFC4"
assert len(model.by_type("IfcWall")) == 1
assert len(model.by_type("IfcOpeningElement")) == 1
assert len(model.by_type("IfcDoor")) == 1
wall = model.by_type("IfcWall")[0]
opening = model.by_type("IfcOpeningElement")[0]
door = model.by_type("IfcDoor")[0]
assert wall.HasOpenings[0].RelatedOpeningElement == opening
assert opening.HasFillings[0].RelatedBuildingElement == door
assert abs(door.OverallWidth - 0.9) < 1e-9
assert abs(door.OverallHeight - 2.1) < 1e-9
shape = ifcopenshell.geom.create_shape(ifcopenshell.geom.settings(), wall)
volume = ifcopenshell.util.shape.get_volume(shape.geometry)
# 4 x 0.2 x 3 m wall less a 0.9 x 0.2 x 2.1 m opening.
assert abs(volume - 2.022) < 1e-6, volume
print("IFC4 reference: schema, wall/opening/door relationships and cutout geometry passed")
