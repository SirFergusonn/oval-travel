import { describe, expect, it } from 'vitest'
import { cityIata, AEROPUERTOS } from './travel-catalogs'

describe('Catálogo IATA', () => {
  it.each([
    ['Bogotá', 'BOG'],
    ['bogota', 'BOG'],
    ['  BOGOTÁ  ', 'BOG'],
    ['Cúcuta', 'CUC'],
    ['Lima', 'LIM'],
    ['Madrid', 'MAD'],
    ['París', 'PAR'],
    ['São Paulo', 'SAO'],
    ['Nueva York', 'NYC'],
    ['Medellín', 'MDE'],
    ['Houston', 'HOU'],
    ['Dallas', 'DFW'],
    ['Panamá', 'PTY'],
    ['Ciudad desconocida', ''],
    ['', ''],
  ])('resuelve %s como %s', (city, code) => {
    expect(cityIata(city)).toBe(code)
  })

  it('no contiene códigos duplicados', () => {
    const codes = AEROPUERTOS.map(a => a.code)
    expect(new Set(codes).size).toBe(codes.length)
  })
})
