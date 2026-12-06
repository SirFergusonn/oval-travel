import csv
import io
import json
import re
import unicodedata
from pathlib import Path
from urllib.request import urlopen

URL = (
    "https://raw.githubusercontent.com/"
    "jpatokal/openflights/master/data/airlines.dat"
)

def normalize(value):
    return "".join(
        c for c in unicodedata.normalize("NFD", value.lower())
        if not unicodedata.combining(c)
    )

with urlopen(URL, timeout=30) as response:
    raw = response.read().decode("utf-8")

airlines = {}

for row in csv.reader(io.StringIO(raw)):
    if len(row) != 8:
        continue

    _, name, _, iata, icao, _, country, active = row

    name = name.strip()
    iata = iata.strip().upper()

    if active.upper() != "Y":
        continue

    if not re.fullmatch(r"[A-Z0-9]{2}", iata):
        continue

    if not name or name == r"\N":
        continue

    if re.search(r"\bcargo\b|freight|air ambulance", name, re.I):
        continue

    airlines[(iata, normalize(name))] = {
        "name": name,
        "code": iata,
        "country": country if country != r"\N" else "",
    }

# Prioridad comercial para Colombia y la región.
preferred = [
    ("AV", "Avianca", "Colombia"),
    ("LA", "LATAM", "Chile"),
    ("JA", "JetSMART", "Chile"),
    ("P5", "Wingo", "Colombia"),
    ("9R", "SATENA", "Colombia"),
    ("VE", "Clic", "Colombia"),
    ("CM", "Copa Airlines", "Panama"),
    ("AA", "American Airlines", "United States"),
    ("UA", "United Airlines", "United States"),
    ("DL", "Delta Air Lines", "United States"),
    ("IB", "Iberia", "Spain"),
    ("UX", "Air Europa", "Spain"),
    ("AM", "Aeroméxico", "Mexico"),
    ("AF", "Air France", "France"),
    ("KL", "KLM", "Netherlands"),
    ("G3", "GOL", "Brazil"),
    ("AD", "Azul", "Brazil"),
    ("AR", "Aerolíneas Argentinas", "Argentina"),
    ("AC", "Air Canada", "Canada"),
    ("B6", "JetBlue", "United States"),
    ("NK", "Spirit Airlines", "United States"),
    ("LH", "Lufthansa", "Germany"),
    ("BA", "British Airways", "United Kingdom"),
    ("EK", "Emirates", "United Arab Emirates"),
    ("QR", "Qatar Airways", "Qatar"),
    ("TK", "Turkish Airlines", "Turkey"),
    ("VY", "Vueling", "Spain"),
    ("FR", "Ryanair", "Ireland"),
    ("U2", "easyJet", "United Kingdom"),
    ("Y4", "Volaris", "Mexico"),
    ("VB", "Viva Aerobus", "Mexico"),
]

codes = {code for code, _, _ in preferred}

result = [
    {"name": name, "code": code, "country": country}
    for code, name, country in preferred
]

result += sorted(
    [a for a in airlines.values() if a["code"] not in codes],
    key=lambda a: normalize(a["name"]),
)

assert len(result) > 100, "Catálogo incompleto"

path = Path("src/config/airlines.json")
path.write_text(
    json.dumps(result, ensure_ascii=False, separators=(",", ":")) + "\n",
    encoding="utf-8",
)

Path("src/config/airlines.LICENSE.md").write_text(
    "# Airline catalog\n\n"
    "Source: https://openflights.org/data\n\n"
    "Derived database licensed under ODbL 1.0.\n"
    "Individual database contents: DbCL 1.0.\n\n"
    "https://opendatacommons.org/licenses/odbl/1-0/\n"
    "https://opendatacommons.org/licenses/dbcl/1-0/\n\n"
    "Filtered and supplemented for Oval corporate travel.\n"
    "Airline operating status is not guaranteed.\n",
    encoding="utf-8",
)

print(f"Aerolíneas disponibles: {len(result)}")
print(f"Países: {len(set(a['country'] for a in result if a['country']))}")
print(f"Tamaño: {path.stat().st_size / 1024:.1f} KB")
