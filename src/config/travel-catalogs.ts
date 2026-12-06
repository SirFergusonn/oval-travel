import internationalAirports from './iata-airports.generated.json'

const CIUDADES_BASE = [
  'Bogotá', 'Medellín', 'Cali', 'Barranquilla',
  'Cartagena', 'Cúcuta', 'Bucaramanga', 'Pereira',
  'Santa Marta', 'Manizales', 'Armenia', 'Ibagué',
  'Montería', 'Valledupar', 'Pasto', 'Neiva',
  'Villavicencio', 'Riohacha', 'Sincelejo',
  'Ciudad de Panamá', 'Ciudad de México',
  'Lima', 'Quito', 'Miami', 'Madrid',
  'Santiago de Chile', 'Buenos Aires',
]

export const AEROPUERTOS = [
  { code: 'BOG', city: 'Bogotá' },
  { code: 'MDE', city: 'Medellín / Rionegro' },
  { code: 'EOH', city: 'Medellín' },
  { code: 'CLO', city: 'Cali' },
  { code: 'BAQ', city: 'Barranquilla' },
  { code: 'CTG', city: 'Cartagena' },
  { code: 'CUC', city: 'Cúcuta' },
  { code: 'BGA', city: 'Bucaramanga' },
  { code: 'PEI', city: 'Pereira' },
  { code: 'SMR', city: 'Santa Marta' },
  { code: 'MZL', city: 'Manizales' },
  { code: 'AXM', city: 'Armenia' },
  { code: 'IBE', city: 'Ibagué' },
  { code: 'MTR', city: 'Montería' },
  { code: 'VUP', city: 'Valledupar' },
  { code: 'PSO', city: 'Pasto' },
  { code: 'NVA', city: 'Neiva' },
  { code: 'VVC', city: 'Villavicencio' },
  { code: 'RCH', city: 'Riohacha' },
  { code: 'CZU', city: 'Corozal / Sincelejo' },
  { code: 'ADZ', city: 'San Andrés' },
  { code: 'PTY', city: 'Ciudad de Panamá' },
  { code: 'MEX', city: 'Ciudad de México' },
  { code: 'LIM', city: 'Lima' },
  { code: 'UIO', city: 'Quito' },
  { code: 'MIA', city: 'Miami' },
  { code: 'MAD', city: 'Madrid' },
  { code: 'SCL', city: 'Santiago de Chile' },
  { code: 'EZE', city: 'Buenos Aires' },

  { code: 'AUC', city: 'Arauca' },
  { code: 'EYP', city: 'Yopal' },
  { code: 'FLA', city: 'Florencia' },
  { code: 'LET', city: 'Leticia' },
  { code: 'UIB', city: 'Quibdó' },
  { code: 'APO', city: 'Apartadó' },
  { code: 'TCO', city: 'Tumaco' },
  { code: 'GPI', city: 'Guapi' },
  { code: 'PVA', city: 'Providencia' },
  { code: 'SJE', city: 'San José del Guaviare' },
  { code: 'MVP', city: 'Mitú' },
  { code: 'PCR', city: 'Puerto Carreño' },
  { code: 'PUU', city: 'Puerto Asís' },
  { code: 'GYE', city: 'Guayaquil' },
  { code: 'CUZ', city: 'Cusco' },
  { code: 'AQP', city: 'Arequipa' },
  { code: 'LPB', city: 'La Paz' },
  { code: 'VVI', city: 'Santa Cruz de la Sierra' },
  { code: 'ASU', city: 'Asunción' },
  { code: 'MVD', city: 'Montevideo' },
  { code: 'AEP', city: 'Buenos Aires' },
  { code: 'GRU', city: 'São Paulo' },
  { code: 'CGH', city: 'São Paulo' },
  { code: 'GIG', city: 'Río de Janeiro' },
  { code: 'SDU', city: 'Río de Janeiro' },
  { code: 'BSB', city: 'Brasilia' },
  { code: 'CNF', city: 'Belo Horizonte' },
  { code: 'REC', city: 'Recife' },
  { code: 'CCS', city: 'Caracas' },
  { code: 'MAR', city: 'Maracaibo' },
  { code: 'SJO', city: 'San José de Costa Rica' },
  { code: 'GUA', city: 'Ciudad de Guatemala' },
  { code: 'SAL', city: 'San Salvador' },
  { code: 'MGA', city: 'Managua' },
  { code: 'SDQ', city: 'Santo Domingo' },
  { code: 'PUJ', city: 'Punta Cana' },
  { code: 'SJU', city: 'San Juan' },
  { code: 'HAV', city: 'La Habana' },
  { code: 'CUN', city: 'Cancún' },
  { code: 'GDL', city: 'Guadalajara' },
  { code: 'MTY', city: 'Monterrey' },
  { code: 'TIJ', city: 'Tijuana' },
  { code: 'NLU', city: 'Ciudad de México' },
  { code: 'JFK', city: 'Nueva York' },
  { code: 'LGA', city: 'Nueva York' },
  { code: 'FLL', city: 'Fort Lauderdale' },
  { code: 'MCO', city: 'Orlando' },
  { code: 'ATL', city: 'Atlanta' },
  { code: 'ORD', city: 'Chicago' },
  { code: 'MDW', city: 'Chicago' },
  { code: 'LAX', city: 'Los Ángeles' },
  { code: 'SFO', city: 'San Francisco' },
  { code: 'BOS', city: 'Boston' },
  { code: 'IAH', city: 'Houston' },
  { code: 'HOU', city: 'Houston' },
  { code: 'DFW', city: 'Dallas' },
  { code: 'DAL', city: 'Dallas' },
  { code: 'SEA', city: 'Seattle' },
  { code: 'DEN', city: 'Denver' },
  { code: 'LAS', city: 'Las Vegas' },
  { code: 'YYZ', city: 'Toronto' },
  { code: 'YUL', city: 'Montreal' },
  { code: 'YVR', city: 'Vancouver' },
  { code: 'BCN', city: 'Barcelona' },
  { code: 'VLC', city: 'Valencia' },
  { code: 'AGP', city: 'Málaga' },
  { code: 'SVQ', city: 'Sevilla' },
  { code: 'LIS', city: 'Lisboa' },
  { code: 'OPO', city: 'Oporto' },
  { code: 'LHR', city: 'Londres' },
  { code: 'LGW', city: 'Londres' },
  { code: 'CDG', city: 'París' },
  { code: 'ORY', city: 'París' },
  { code: 'AMS', city: 'Ámsterdam' },
  { code: 'FRA', city: 'Fráncfort' },
  { code: 'MUC', city: 'Múnich' },
  { code: 'BER', city: 'Berlín' },
  { code: 'FCO', city: 'Roma' },
  { code: 'MXP', city: 'Milán' },
  { code: 'ZRH', city: 'Zúrich' },
  { code: 'GVA', city: 'Ginebra' },
  { code: 'BRU', city: 'Bruselas' },
  { code: 'VIE', city: 'Viena' },
  { code: 'IST', city: 'Estambul' },
  { code: 'DXB', city: 'Dubái' },
  { code: 'DOH', city: 'Doha' },
  { code: 'SIN', city: 'Singapur' },
  { code: 'HKG', city: 'Hong Kong' },
  { code: 'HND', city: 'Tokio' },
  { code: 'NRT', city: 'Tokio' },
  { code: 'ICN', city: 'Seúl' },
  { code: 'PEK', city: 'Pekín' },
  { code: 'PKX', city: 'Pekín' },
  { code: 'PVG', city: 'Shanghái' },
  { code: 'SHA', city: 'Shanghái' },
  { code: 'BKK', city: 'Bangkok' },
  { code: 'DEL', city: 'Nueva Delhi' },
  { code: 'BOM', city: 'Bombay' },
  { code: 'SYD', city: 'Sídney' },
  { code: 'MEL', city: 'Melbourne' },
  { code: 'AKL', city: 'Auckland' },
  { code: 'JNB', city: 'Johannesburgo' },
  { code: 'CPT', city: 'Ciudad del Cabo' },
  { code: 'CAI', city: 'El Cairo' },
]


export const CIUDADES = Array.from(new Set([
  ...CIUDADES_BASE,
  ...AEROPUERTOS.map(a => a.city),
]))

function normalizeCity(value: string): string {
  return value.normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .trim()
    .toLowerCase()
}

const internationalCityIndex = new Map<string, Set<string>>()

for (const airport of internationalAirports) {
  const key = normalizeCity(airport.city)
  const codes = internationalCityIndex.get(key) ?? new Set<string>()
  codes.add(airport.code)
  internationalCityIndex.set(key, codes)
}

export const IATA_AIRPORT_COUNT = internationalAirports.length

function legacyCityIata(city: string): string {
  const key = normalizeCity(city)

  const references: Record<string, string> = {
    // Colombia
    'medellin': 'MDE',
    'medellin / rionegro': 'MDE',
    'rionegro': 'MDE',
    'sincelejo': 'CZU',

    // Latinoamérica
    'panama': 'PTY',
    'ciudad de panama': 'PTY',
    'panama city': 'PTY',
    'tocumen': 'PTY',
    'ciudad de mexico': 'MEX',
    'mexico city': 'MEX',
    'buenos aires': 'BUE',
    'sao paulo': 'SAO',
    'rio de janeiro': 'RIO',
    'santa cruz de la sierra': 'VVI',
    'santiago de chile': 'SCL',
    'san jose de costa rica': 'SJO',

    // Norteamérica
    'miami': 'MIA',
    'nueva york': 'NYC',
    'new york': 'NYC',
    'chicago': 'CHI',
    'houston': 'HOU',
    'dallas': 'DFW',
    'orlando': 'ORL',
    'seattle': 'SEA',
    'atlanta': 'ATL',
    'toronto': 'YTO',
    'montreal': 'YMQ',

    // Europa
    'londres': 'LON',
    'london': 'LON',
    'paris': 'PAR',
    'roma': 'ROM',
    'rome': 'ROM',
    'milan': 'MIL',
    'milano': 'MIL',
    'helsinki': 'HEL',
    'helsinki (vantaa)': 'HEL',
    'reykjavik': 'REK',
    'reikiavik': 'REK',
    'estocolmo': 'STO',
    'stockholm': 'STO',
    'moscu': 'MOW',
    'moscow': 'MOW',
    'tenerife': 'TCI',

    // Asia
    'tokio': 'TYO',
    'tokyo': 'TYO',
    'pekin': 'BJS',
    'beijing': 'BJS',
    'shanghai': 'SHA',
    'seul': 'SEL',
    'seoul': 'SEL',
    'osaka': 'OSA',
    'sapporo': 'SPK',
    'yakarta': 'JKT',
    'jakarta': 'JKT',
    'bangkok': 'BKK',

    // África y Oceanía
    'johannesburgo': 'JNB',
    'johannesburg': 'JNB',
    'nairobi': 'NBO',
    'melbourne': 'MEL',
  }

  if (Object.hasOwn(references, key)) {
    return references[key]
  }

  const matches = AEROPUERTOS.filter(
    a => normalizeCity(a.city) === key
  )

  const international = internationalCityIndex.get(key)

  if (matches.length > 1) return ''

  if (matches.length === 1) {
    const code = matches[0].code

    if (international && [...international].some(c => c !== code)) {
      return ''
    }

    return code
  }

  return international?.size === 1
    ? [...international][0]
    : ''
}


const countryNames = new Intl.DisplayNames(['es'], {
  type: 'region',
})

const airportCountries = new Map(
  internationalAirports.map(a => [a.code, a.country])
)

const metroCountries: Record<string, string> = {
  BUE: 'AR',
  SAO: 'BR',
  RIO: 'BR',
  NYC: 'US',
  CHI: 'US',
  ORL: 'US',
  YTO: 'CA',
  YMQ: 'CA',
  LON: 'GB',
  PAR: 'FR',
  ROM: 'IT',
  MIL: 'IT',
  REK: 'IS',
  STO: 'SE',
  MOW: 'RU',
  TCI: 'ES',
  TYO: 'JP',
  BJS: 'CN',
  SEL: 'KR',
  OSA: 'JP',
  SPK: 'JP',
  JKT: 'ID',
}

function matchesCountry(
  region: string,
  country: string,
): boolean {
  const key = normalizeCity(country)

  return normalizeCity(region) === key ||
    normalizeCity(countryNames.of(region) || region) === key
}

export function cityIata(
  city: string,
  country?: string,
): string {
  if (!country?.trim()) return legacyCityIata(city)

  const key = normalizeCity(city)
  const reference = legacyCityIata(city)

  const region = metroCountries[reference] ||
    airportCountries.get(reference)

  if (region && matchesCountry(region, country)) {
    return reference
  }

  const codes = new Set(
    internationalAirports
      .filter(a =>
        normalizeCity(a.city) === key &&
        matchesCountry(a.country, country)
      )
      .map(a => a.code)
  )

  return codes.size === 1 ? [...codes][0] : ''
}

// Referencia IATA para resumenes sin pais disponible.
export function summaryCityIata(city: string): string {
  const key = normalizeCity(city)
  const reference = cityIata(city)

  if (!reference) return ''

  const countries = new Set(
    internationalAirports
      .filter(a => normalizeCity(a.city) === key)
      .map(a => a.country)
  )

  const referenceCountry =
    metroCountries[reference] ||
    airportCountries.get(reference)

  if (referenceCountry) {
    countries.add(referenceCountry)
  }

  return countries.size === 1 ? reference : ''
}

export const AEROLINEAS = [
  'Avianca', 'LATAM', 'JetSMART', 'Wingo',
  'SATENA', 'Clic', 'Copa Airlines',
  'American Airlines', 'United Airlines',
  'Delta Air Lines', 'Iberia', 'Air Europa',
  'Aeroméxico', 'Air France', 'KLM',
]

export const PAISES = [
  'Colombia', 'Panamá', 'México', 'Perú',
  'Ecuador', 'Chile', 'Argentina', 'Brasil',
  'Estados Unidos', 'Canadá', 'España',
  'Francia', 'Alemania', 'Reino Unido',
]

export const ZONAS_HORARIAS = [
  'America/Bogota',
  'America/Panama',
  'America/Mexico_City',
  'America/Lima',
  'America/Guayaquil',
  'America/Santiago',
  'America/Argentina/Buenos_Aires',
  'America/Sao_Paulo',
  'America/New_York',
  'America/Chicago',
  'America/Los_Angeles',
  'Europe/Madrid',
  'Europe/London',
]
