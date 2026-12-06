import csv
import io
import json
import re
from pathlib import Path
from urllib.request import urlopen

url = "https://ourairports.com/data/airports.csv"

print("Descargando catálogo internacional...")

with urlopen(url, timeout=90) as response:
    content = response.read().decode("utf-8-sig")

airports = {}

for row in csv.DictReader(io.StringIO(content)):
    code = row["iata_code"].strip().upper()
    city = row["municipality"].strip()

    if not re.fullmatch(r"[A-Z]{3}", code):
        continue

    if row["type"] not in {
        "large_airport",
        "medium_airport",
        "small_airport",
    }:
        continue

    if row["scheduled_service"] != "yes":
        continue

    if not city:
        continue

    airports[code] = {
        "code": code,
        "city": city,
        "country": row["iso_country"],
    }

assert len(airports) > 1000, "Catálogo incompleto"

for code in ["BOG", "MDE", "CUC", "PTY", "MAD", "MIA"]:
    assert code in airports, f"Falta {code}"

rows = sorted(
    airports.values(),
    key=lambda x: (x["country"], x["city"], x["code"])
)

path = Path("src/config/iata-airports.generated.json")

path.write_text(
    json.dumps(
        rows,
        ensure_ascii=False,
        separators=(",", ":")
    ) + "\n",
    encoding="utf-8"
)

print("\nCATÁLOGO GENERADO")
print("Códigos IATA:", len(rows))
print("Países y territorios:", len({
    x["country"] for x in rows
}))
print("Ciudades:", len({
    (x["city"], x["country"]) for x in rows
}))
print("Tamaño:", round(path.stat().st_size / 1024, 1), "KB")
print("Archivo:", path)
