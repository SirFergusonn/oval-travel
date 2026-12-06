import { describe, expect, it } from 'vitest'
import airports from './iata-airports.generated.json'
import { cityIata, IATA_AIRPORT_COUNT } from './travel-catalogs'

describe('Catálogo IATA internacional', () => {
  it('contiene miles de aeropuertos', () => {
    expect(IATA_AIRPORT_COUNT).toBeGreaterThan(3000)
  })

  it('no contiene códigos duplicados', () => {
    expect(new Set(airports.map(a => a.code)).size)
      .toBe(airports.length)
  })

  it('contiene códigos IATA válidos', () => {
    expect(airports.every(a => /^[A-Z]{3}$/.test(a.code)))
      .toBe(true)
  })

  it('tiene cobertura internacional', () => {
    expect(new Set(airports.map(a => a.country)).size)
      .toBeGreaterThan(200)
  })

  it('reconoce ciudades fuera del catálogo original', () => {
    expect(cityIata('Helsinki')).toBe('HEL')
    expect(cityIata('Reykjavik')).toBe('REK')
    expect(cityIata('Reikiavik')).toBe('REK')
    expect(cityIata('Ciudad de Panamá')).toBe('PTY')
    expect(cityIata('Panama City')).toBe('PTY')
  })

  it('conserva códigos metropolitanos', () => {
    expect(cityIata('Nueva York')).toBe('NYC')
    expect(cityIata('París')).toBe('PAR')
    expect(cityIata('Londres')).toBe('LON')
  })

  it('utiliza referencias visuales para ciudades principales', () => {
    expect(cityIata('Medellín')).toBe('MDE')
    expect(cityIata('Houston')).toBe('HOU')
  })

  it('tolera ciudades desconocidas', () => {
    expect(cityIata('Ciudad inexistente')).toBe('')
  })
})
