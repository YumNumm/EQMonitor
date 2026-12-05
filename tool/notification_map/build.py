#!/usr/bin/env python3
import argparse
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "app/assets/jma_map.pb"
OUTPUT = ROOT / "app/ios/NotificationContentExtension/Resources/area_forecast_local_e.topojson"
AREA_FORECAST_LOCAL_E = 1


def read_varint(buf, pos):
    result = 0
    shift = 0
    while True:
        byte = buf[pos]
        pos += 1
        result |= (byte & 0x7F) << shift
        if byte < 0x80:
            return result, pos
        shift += 7


def read_fields(buf):
    pos = 0
    while pos < len(buf):
        key, pos = read_varint(buf, pos)
        field, wire = key >> 3, key & 7
        if wire == 0:
            value, pos = read_varint(buf, pos)
        elif wire == 1:
            value = buf[pos:pos + 8]
            pos += 8
        elif wire == 2:
            length, pos = read_varint(buf, pos)
            value = buf[pos:pos + length]
            pos += length
        elif wire == 5:
            value = buf[pos:pos + 4]
            pos += 4
        else:
            raise ValueError(f"unsupported wire type {wire}")
        yield field, wire, value


def read_wkb(buf, pos=0):
    order = "<" if buf[pos] == 1 else ">"
    (kind,) = struct.unpack_from(order + "I", buf, pos + 1)
    pos += 5
    kind %= 1000
    if kind == 3:
        (ring_count,) = struct.unpack_from(order + "I", buf, pos)
        pos += 4
        rings = []
        for _ in range(ring_count):
            (point_count,) = struct.unpack_from(order + "I", buf, pos)
            pos += 4
            values = struct.unpack_from(f"{order}{point_count * 2}d", buf, pos)
            pos += point_count * 16
            rings.append([[values[i], values[i + 1]] for i in range(0, len(values), 2)])
        return {"type": "Polygon", "coordinates": rings}, pos
    if kind == 6:
        (polygon_count,) = struct.unpack_from(order + "I", buf, pos)
        pos += 4
        polygons = []
        for _ in range(polygon_count):
            polygon, pos = read_wkb(buf, pos)
            polygons.append(polygon["coordinates"])
        return {"type": "MultiPolygon", "coordinates": polygons}, pos
    raise ValueError(f"unsupported WKB geometry type {kind}")


def read_features(source):
    features = []
    for field, _, layer in read_fields(source.read_bytes()):
        if field != 1:
            continue
        map_type = 0
        items = []
        for layer_field, _, value in read_fields(layer):
            if layer_field == 1:
                map_type = value
            elif layer_field == 2:
                items.append(value)
        if map_type != AREA_FORECAST_LOCAL_E:
            continue
        for item in items:
            code = None
            geometry = None
            for item_field, _, value in read_fields(item):
                if item_field == 2:
                    for property_field, _, text in read_fields(value):
                        if property_field == 1:
                            code = bytes(text).decode()
                elif item_field == 4:
                    geometry, _ = read_wkb(bytes(value))
            if code and geometry:
                features.append({
                    "type": "Feature",
                    "properties": {"code": code},
                    "geometry": geometry,
                })
    return features


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--simplify", default="5%")
    parser.add_argument("--quantization", default="20000")
    parser.add_argument("--min-island-area", default="2km2")
    args = parser.parse_args()

    features = read_features(SOURCE)
    if not features:
        sys.exit("no AREA_FORECAST_LOCAL_E features in jma_map.pb")

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "regions.geojson"
        source.write_text(json.dumps({"type": "FeatureCollection", "features": features}))
        subprocess.run(
            [
                "npx", "--yes", "mapshaper@0.6.102", str(source),
                "-dissolve", "code",
                "-simplify", args.simplify, "weighted", "keep-shapes",
                "-filter-islands", f"min-area={args.min_island_area}",
                "-rename-layers", "regions",
                "-o", str(OUTPUT), "format=topojson", f"quantization={args.quantization}",
            ],
            check=True,
        )
    print(f"{OUTPUT.relative_to(ROOT)}: {OUTPUT.stat().st_size} bytes, {len(features)} features")


if __name__ == "__main__":
    main()
