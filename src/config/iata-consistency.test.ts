import { describe, expect, it } from 'vitest'
import { cityIata } from './travel-catalogs'
import { searchCities } from './city-search'

describe('Consistencia entre buscador e itinerarios', () => {
  it.each([
    ['Medellín', 'MDE', 'Colombia'],
    ['Panamá', 'PTY', 'Panamá'],
    ['Miami', 'MIA', 'Estados Unidos'],
    ['Ciudad de México', 'MEX', 'México'],
    ['Toronto', 'YTO', 'Canadá'],
    ['Montreal', 'YMQ', 'Canadá'],
    ['Roma', 'ROM', 'Italia'],
    ['París', 'PAR', 'Francia'],
    ['Londres', 'LON', 'Reino Unido'],
    ['Seúl', 'SEL', 'Corea del Sur'],
    ['Osaka', 'OSA', 'Japón'],
    ['Nueva York', 'NYC', 'Estados Unidos'],
  ])('mantiene consistencia para %s', (city, code, country) => {
    expect(cityIata(city)).toBe(code)

    expect(searchCities(city)).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          city,
          code,
          country,
        }),
      ]),
    )
  })

  it.each([
    'Portland',
    'Albany',
    'Springfield',
    'Charleston',
  ])('no asigna códigos arbitrarios a %s', city => {
    expect(cityIata(city)).toBe('')
  })
})
