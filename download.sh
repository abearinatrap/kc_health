#!/usr/bin/env bash
set -euo pipefail

if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 is required to run this script." >&2
    exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export SCRIPT_DIR

python3 <<'PY'
import csv
import json
import os
import urllib.parse
import urllib.request


BASE = "https://services.arcgis.com/Ej0PsM5Aw677QF1W/arcgis/rest/services/EPL_BusinessPoint/FeatureServer"
NAMES = ("facilities", "inspections", "violations")
BATCH_SIZE = 500


def post_json(url, data):
    body = urllib.parse.urlencode(data).encode("utf-8")
    request = urllib.request.Request(url, data=body, method="POST")
    with urllib.request.urlopen(request) as response:
        return json.load(response)


def write_csv(path, rows):
    fieldnames = []
    seen = set()

    for row in rows:
        for key in row:
            if key not in seen:
                seen.add(key)
                fieldnames.append(key)

    with open(path, "w", newline="", encoding="utf-8") as output:
        writer = csv.DictWriter(output, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


data_dir = os.path.join(os.environ["SCRIPT_DIR"], "data")
os.makedirs(data_dir, exist_ok=True)

for layer, name in enumerate(NAMES):
    id_response = post_json(
        f"{BASE}/{layer}/query",
        {
            "f": "json",
            "where": "1=1",
            "returnIdsOnly": "true",
        },
    )

    ids = id_response.get("objectIds") or []
    rows = []

    for offset in range(0, len(ids), BATCH_SIZE):
        batch = ",".join(str(object_id) for object_id in ids[offset : offset + BATCH_SIZE])
        response = post_json(
            f"{BASE}/{layer}/query",
            {
                "f": "json",
                "objectIds": batch,
                "outFields": "*",
                "returnGeometry": "false",
            },
        )

        for feature in response.get("features", []):
            rows.append(feature.get("attributes", {}))

    output = os.path.join(data_dir, f"{name}.csv")
    write_csv(output, rows)
    print(f"{name}: {len(rows)} records")
PY
