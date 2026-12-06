import { cityIata } from './travel-catalogs'
import airports from './iata-airports.generated.json'

export interface CityOption {
  city: string
  country: string
  code: string
}

const countries = new Intl.DisplayNames(['es'], {
  type: 'region',
})

function normalize(value: string) {
  return value.normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .trim()
    .toLowerCase()
}

const preferred: CityOption[] = [
  { city: 'Bogotá', country: 'Colombia', code: 'BOG' },
  { city: 'Medellín', country: 'Colombia', code: '' },
  { city: 'Cúcuta', country: 'Colombia', code: 'CUC' },
  { city: 'Cali', country: 'Colombia', code: 'CLO' },
  { city: 'Cartagena', country: 'Colombia', code: 'CTG' },
  { city: 'Barranquilla', country: 'Colombia', code: 'BAQ' },
  { city: 'Panamá', country: 'Panamá', code: 'PTY' },
  { city: 'París', country: 'Francia', code: 'PAR' },
  { city: 'Madrid', country: 'España', code: 'MAD' },
  { city: 'Barcelona', country: 'España', code: 'BCN' },
  { city: 'Nueva York', country: 'Estados Unidos', code: 'NYC' },
  { city: 'Londres', country: 'Reino Unido', code: 'LON' },
  { city: 'Ciudad de México', country: 'México', code: '' },
  { city: 'São Paulo', country: 'Brasil', code: 'SAO' },
  { city: 'Buenos Aires', country: 'Argentina', code: 'BUE' },
  { city: 'Roma', country: 'Italia', code: 'ROM' },
  { city: 'Tokio', country: 'Japón', code: 'TYO' },
  { city: 'Helsinki', country: 'Finlandia', code: 'HEL' },
]

const additionalCities: [string, string][] = [
  ['Bucaramanga', 'Colombia'],
  ['Pereira', 'Colombia'],
  ['Santa Marta', 'Colombia'],
  ['Manizales', 'Colombia'],
  ['Armenia', 'Colombia'],
  ['Ibagué', 'Colombia'],
  ['Montería', 'Colombia'],
  ['Valledupar', 'Colombia'],
  ['Pasto', 'Colombia'],
  ['Neiva', 'Colombia'],
  ['Villavicencio', 'Colombia'],
  ['Sincelejo', 'Colombia'],
  ['San Andrés', 'Colombia'],
  ['Ciudad de Panamá', 'Panamá'],
  ['Santiago de Chile', 'Chile'],
  ['Lima', 'Perú'],
  ['Quito', 'Ecuador'],
  ['Guayaquil', 'Ecuador'],
  ['Santa Cruz de la Sierra', 'Bolivia'],
  ['Río de Janeiro', 'Brasil'],
  ['San José de Costa Rica', 'Costa Rica'],
  ['Ciudad de Guatemala', 'Guatemala'],
  ['La Habana', 'Cuba'],
  ['Miami', 'Estados Unidos'],
  ['Houston', 'Estados Unidos'],
  ['Dallas', 'Estados Unidos'],
  ['Chicago', 'Estados Unidos'],
  ['Orlando', 'Estados Unidos'],
  ['Los Ángeles', 'Estados Unidos'],
  ['Toronto', 'Canadá'],
  ['Montreal', 'Canadá'],
  ['Milán', 'Italia'],
  ['Ámsterdam', 'Países Bajos'],
  ['Fráncfort', 'Alemania'],
  ['Múnich', 'Alemania'],
  ['Berlín', 'Alemania'],
  ['Zúrich', 'Suiza'],
  ['Ginebra', 'Suiza'],
  ['Bruselas', 'Bélgica'],
  ['Viena', 'Austria'],
  ['Estocolmo', 'Suecia'],
  ['Moscú', 'Rusia'],
  ['Reikiavik', 'Islandia'],
  ['Estambul', 'Turquía'],
  ['Dubái', 'Emiratos Árabes Unidos'],
  ['Pekín', 'China'],
  ['Shanghái', 'China'],
  ['Seúl', 'Corea del Sur'],
  ['Osaka', 'Japón'],
  ['Sapporo', 'Japón'],
  ['Yakarta', 'Indonesia'],
  ['Nueva Delhi', 'India'],
  ['Bombay', 'India'],
  ['Sídney', 'Australia'],
  ['Johannesburgo', 'Sudáfrica'],
  ['Ciudad del Cabo', 'Sudáfrica'],
  ['El Cairo', 'Egipto'],
]

for (const [city, country] of additionalCities) {
  preferred.push({
    city,
    country,
    code: cityIata(city, country),
  })
}

for (const city of preferred) {
  city.code = cityIata(city.city, city.country)
}

const catalog = new Map<string, CityOption>()

function keyOf(city: CityOption) {
  return normalize(city.city) + '|' + normalize(city.country)
}

for (const airport of airports) {
  const city: CityOption = {
    city: airport.city,
    country: countries.of(airport.country) || airport.country,
    code: airport.code,
  }

  const key = keyOf(city)
  const previous = catalog.get(key)

  if (previous) {
    catalog.set(key, { ...previous, code: '' })
  } else {
    catalog.set(key, city)
  }
}

for (const city of preferred) {
  catalog.set(keyOf(city), city)
}

const preferredKeys = new Set(preferred.map(keyOf))

const cities = [
  ...preferred,
  ...[...catalog.values()].filter(
    city => !preferredKeys.has(keyOf(city)),
  ),
].map(city => ({
  ...city,
  code: cityIata(city.city, city.country),
  search: normalize(city.city),
}))

export function searchCities(query: string): CityOption[] {
  const q = normalize(query)

  if (!q) return preferred.slice(0, 8)

  const matches = cities.filter(city =>
    city.search.includes(q) ||
    city.code.toLowerCase() === q,
  )

  return matches.sort((a, b) => {
    const score = (city: typeof a) =>
      city.search === q ? 0 :
      city.code.toLowerCase() === q ? 1 :
      city.search.startsWith(q) ? 2 : 3

    return score(a) - score(b)
  }).slice(0, 8)
}
