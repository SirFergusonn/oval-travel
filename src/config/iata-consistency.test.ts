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


describe('Ciudades y países', () => {
  it.each([
    ['London', 'Canadá', 'YXU'],
    ['London', 'Reino Unido', 'LON'],
    ['París', 'Francia', 'PAR'],
    ['Roma', 'Italia', 'ROM'],
    ['Panama City', 'Panamá', 'PTY'],
    ['Medellín', 'Colombia', 'MDE'],
  ])('resuelve %s en %s', (city, country, code) => {
    expect(cityIata(city, country)).toBe(code)
  })

  it('no asigna códigos metropolitanos de otro país', () => {
    expect(cityIata('Paris', 'Estados Unidos')).not.toBe('PAR')
    expect(cityIata('Panama City', 'Estados Unidos')).not.toBe('PTY')
    expect(cityIata('London', 'Canadá')).not.toBe('LON')
    expect(cityIata('Rome', 'Estados Unidos')).not.toBe('ROM')
  })

  it('distingue London por país en el buscador', () => {
    expect(searchCities('London')).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          country: 'Canadá',
          code: 'YXU',
        }),
        expect.objectContaining({
          country: 'Reino Unido',
          code: 'LON',
        }),
      ])
    )
  })
})
