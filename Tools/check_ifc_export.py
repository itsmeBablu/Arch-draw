"""Check a SmartBAU IFC preview against its JSON source using IfcOpenShell.

Usage: python3 Tools/check_ifc_export.py SOURCE.json PREVIEW.ifc
Requires an optional development installation of IfcOpenShell with geometry.
This checks a limited subset, not full IFC certification or viewer behavior.
"""
import json
import math
import sys
import uuid

import ifcopenshell
import ifcopenshell.geom
import ifcopenshell.guid
import ifcopenshell.util.placement
import ifcopenshell.util.shape
import ifcopenshell.validate

if len(sys.argv) != 3:
    raise SystemExit(__doc__)
with open(sys.argv[1], encoding="utf-8") as source:
    project = json.load(source)
model = ifcopenshell.open(sys.argv[2])
logger = ifcopenshell.validate.json_logger()
ifcopenshell.validate.validate(model, logger)
if logger.statements:
    raise SystemExit(f"IFC attribute validation failed: {logger.statements}")
assert model.schema == "IFC4"
assert model.by_type("IfcProject")[0].Name == project["name"], "Project name changed during IFC round trip"
root_ids = [item.GlobalId for item in model.by_type("IfcRoot")]
assert len(root_ids) == len(set(root_ids)), "Duplicate IFC GlobalIds"
if "id" in project:
    assert model.by_type("IfcProject")[0].GlobalId == ifcopenshell.guid.compress(project["id"])
assert len(model.by_type("IfcWall")) == len(project["walls"])
settings = ifcopenshell.geom.settings()
for source_wall in project["walls"]:
    wall = model.by_guid(ifcopenshell.guid.compress(source_wall["id"]))
    assert wall.is_a("IfcWall")
    level = source_wall.get("levelID") or "00000000-0000-0000-0000-000000000001"
    if level.lower() == "00000000-0000-0000-0000-000000000001":
        # Versioned SmartBAU mapping for the shared native ground-level ID.
        project_id = uuid.UUID(hex=ifcopenshell.guid.expand(model.by_type("IfcProject")[0].GlobalId))
        mask = bytes([0x53, 0x6d, 0x61, 0x72, 0x74, 0x42, 0, 0x55, 0, 0x41, 0x72, 0x63, 0x68, 0x47, 0x72, 0x64])
        level = str(uuid.UUID(bytes=bytes(a ^ b for a, b in zip(project_id.bytes, mask))))
    assert wall.ContainedInStructure[0].RelatingStructure.GlobalId == ifcopenshell.guid.compress(level)
    openings = source_wall.get("openings", [])
    assert len(wall.HasOpenings) == len(openings)
    for source_opening in openings:
        element = model.by_guid(ifcopenshell.guid.compress(source_opening["id"]))
        assert element.is_a("IfcWindow" if source_opening.get("kind") == "window" else "IfcDoor")
        assert abs(element.OverallWidth - source_opening["width"]) < 1e-8
        assert abs(element.OverallHeight - source_opening["height"]) < 1e-8
        assert len(element.FillsVoids) == 1
        assert element.FillsVoids[0].RelatingOpeningElement.VoidsElements[0].RelatingBuildingElement == wall
        ifcopenshell.geom.create_shape(settings, element)
    start, end = source_wall["start"], source_wall["end"]
    length = math.hypot(end["x"] - start["x"], end["y"] - start["y"])
    thickness = source_wall["thickness"]
    qtos = [rel.RelatingPropertyDefinition for rel in wall.IsDefinedBy
            if rel.is_a("IfcRelDefinesByProperties") and rel.RelatingPropertyDefinition.is_a("IfcElementQuantity")]
    assert len(qtos) == 1 and qtos[0].Name == "Qto_WallBaseQuantities"
    quantities = {item.Name: item.LengthValue for item in qtos[0].Quantities}
    assert set(quantities) == {"Length", "Width", "Height"}
    for key, expected_value in [("Length", length), ("Width", thickness), ("Height", source_wall["height"])]:
        assert math.isclose(quantities[key], expected_value, abs_tol=1e-8), (key, quantities[key], expected_value)
    expected = length * thickness * source_wall["height"] - sum(o["width"] * thickness * o["height"] for o in openings)
    shape = ifcopenshell.geom.create_shape(settings, wall)
    volume = ifcopenshell.util.shape.get_volume(shape.geometry)
    assert math.isclose(volume, expected, abs_tol=1e-6), (wall.GlobalId, volume, expected)
furniture = project.get("furniture") or []
assert len(model.by_type("IfcFurniture")) == len(furniture)
for source_item in furniture:
    item = model.by_guid(ifcopenshell.guid.compress(source_item["id"]))
    assert item.is_a("IfcFurniture") and item.ObjectType == source_item["kind"]
    storey = item.ContainedInStructure[0].RelatingStructure
    level = source_item["levelID"]
    if level.lower() == "00000000-0000-0000-0000-000000000001":
        project_id = uuid.UUID(hex=ifcopenshell.guid.expand(model.by_type("IfcProject")[0].GlobalId))
        mask = bytes([0x53, 0x6d, 0x61, 0x72, 0x74, 0x42, 0, 0x55, 0, 0x41, 0x72, 0x63, 0x68, 0x47, 0x72, 0x64])
        level = str(uuid.UUID(bytes=bytes(a ^ b for a, b in zip(project_id.bytes, mask))))
    assert storey.GlobalId == ifcopenshell.guid.compress(level)
    transform = ifcopenshell.util.placement.get_local_placement(item.ObjectPlacement)
    assert math.isclose(transform[0, 3], source_item["position"]["x"], abs_tol=1e-8)
    assert math.isclose(transform[1, 3], source_item["position"]["y"], abs_tol=1e-8)
    assert math.isclose(transform[2, 3], storey.Elevation, abs_tol=1e-8)
    assert math.isclose(transform[0, 0], math.cos(source_item["rotation"]), abs_tol=1e-8)
    assert math.isclose(transform[1, 0], math.sin(source_item["rotation"]), abs_tol=1e-8)
    height = 0.75 if source_item["kind"] == "table" else 0.8
    shape = ifcopenshell.geom.create_shape(settings, item)
    assert math.isclose(ifcopenshell.util.shape.get_volume(shape.geometry), source_item["width"] * source_item["depth"] * height, abs_tol=1e-6)
print("IFC4 preview: attributes, IDs, containment, openings, wall volumes, nominal dimensions and furniture placement passed")
