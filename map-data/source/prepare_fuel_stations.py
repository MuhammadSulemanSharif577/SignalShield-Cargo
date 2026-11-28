
import json
from collections import Counter

from shapely.geometry import shape, Point, mapping


INPUT_FILE = "pakistan-fuel-stations.geojson"
OUTPUT_FILE = "pakistan-fuel-stations-clean.geojson"

PETROL_TAGS = {
    "petrol", "Petrol", "gasoline", "petroleum",
    "Super_Petrol", "regular", "super", "premium",
    "e10", "e85", "octane_80", "octane_85",
    "octane_87", "octane_88", "octane_90",
    "octane_91", "octane_92", "octane_95",
    "octane_97", "octane_98", "octane_100"
}

DIESEL_TAGS = {
    "diesel", "diesel_B", "HSD", "HGV_diesel",
    "GTL_diesel", "Hi-Diesel"
}


def has_fuel(properties, tags):
    return any(
        properties.get(f"fuel:{tag}", "").lower() == "yes"
        for tag in tags
    )


def get_station_name(properties):
    return (
        properties.get("name:en")
        or properties.get("name")
        or properties.get("brand:en")
        or properties.get("brand")
        or properties.get("operator")
        or ("CNG Station" if has_fuel(properties, {"cng"}) else "Fuel Station")
    )


def get_representative_point(geometry):
    geom = shape(geometry)

    if geom.is_empty or not geom.is_valid:
        geom = geom.buffer(0)

    if geom.is_empty:
        raise ValueError("Empty or invalid geometry")

    if isinstance(geom, Point):
        return geom

    return geom.representative_point()


def main():
    print("Reading source GeoJSON...")

    with open(INPUT_FILE, "r", encoding="utf-8") as file:
        data = json.load(file)

    selected = {}

    priority = {
        "Point": 3,
        "MultiPolygon": 2,
        "LineString": 1
    }

    total_fuel_features = 0

    for feature in data["features"]:
        properties = feature.get("properties", {})

        if properties.get("amenity") != "fuel":
            continue

        total_fuel_features += 1

        osm_type = properties.get("@type")
        osm_id = properties.get("@id")

        if osm_type is None or osm_id is None:
            continue

        key = (osm_type, osm_id)
        geometry_type = feature["geometry"]["type"]

        if geometry_type not in priority:
            continue

        if (
            key not in selected
            or priority[geometry_type]
            > priority[selected[key]["geometry"]["type"]]
        ):
            selected[key] = feature

    print(f"Original fuel features: {total_fuel_features}")
    print(f"Unique OSM objects: {len(selected)}")
    print("Converting geometries into station coordinates...")

    output_features = []
    geometry_counts = Counter()
    fuel_counts = Counter()

    skipped = 0

    for (osm_type, osm_id), feature in selected.items():
        properties = feature["properties"]
        geometry = feature.get("geometry")

        try:
            point = get_representative_point(geometry)

            longitude = point.x
            latitude = point.y

            if not (-180 <= longitude <= 180):
                raise ValueError("Invalid longitude")

            if not (-90 <= latitude <= 90):
                raise ValueError("Invalid latitude")

        except Exception as error:
            skipped += 1
            print(f"Skipping {osm_type} {osm_id}: {error}")
            continue

        cng = has_fuel(properties, {"cng"})
        petrol = has_fuel(properties, PETROL_TAGS)
        diesel = has_fuel(properties, DIESEL_TAGS)

        name = get_station_name(properties)

        brand = (
            properties.get("brand:en")
            or properties.get("brand")
            or None
        )

        address_parts = [
            properties.get("addr:street"),
            properties.get("addr:suburb"),
            properties.get("addr:city:en")
            or properties.get("addr:city")
        ]

        address = ", ".join(
            str(part) for part in address_parts if part
        ) or None

        output_properties = {
            "osm_type": osm_type,
            "osm_id": osm_id,
            "name": name,
            "brand": brand,
            "operator": properties.get("operator"),
            "address": address,
            "fuel_cng": cng,
            "fuel_petrol": petrol,
            "fuel_diesel": diesel,
            "original_geometry": geometry["type"]
        }

        output_features.append({
            "type": "Feature",
            "geometry": mapping(Point(longitude, latitude)),
            "properties": output_properties
        })

        geometry_counts[geometry["type"]] += 1

        if cng:
            fuel_counts["CNG"] += 1
        if petrol:
            fuel_counts["Petrol"] += 1
        if diesel:
            fuel_counts["Diesel"] += 1

    output = {
        "type": "FeatureCollection",
        "features": output_features
    }

    with open(OUTPUT_FILE, "w", encoding="utf-8") as file:
        json.dump(output, file, ensure_ascii=False, separators=(",", ":"))

    print("\n========== PREPROCESSING SUMMARY ==========")
    print(f"Original fuel features: {total_fuel_features}")
    print(f"Unique OSM objects: {len(selected)}")
    print(f"Successfully processed: {len(output_features)}")
    print(f"Skipped features: {skipped}")
    print(f"Output geometry types: {dict(geometry_counts)}")
    print(f"Stations with CNG tags: {fuel_counts['CNG']}")
    print(f"Stations with Petrol tags: {fuel_counts['Petrol']}")
    print(f"Stations with Diesel tags: {fuel_counts['Diesel']}")
    print(f"Output file: {OUTPUT_FILE}")


if __name__ == "__main__":
    main()
