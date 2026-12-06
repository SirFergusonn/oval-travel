import { describe, expect, it } from 'vitest'
import { searchCities } from './city-search'

describe('Buscador internacional de ciudades', () => {
  it('encuentra París y Panamá por prefijo', () => {
    const results = searchCities('pa')

    expect(results).toEqual(expect.arrayContaining([
      expect.objectContaining({
        city: 'París',
        country: 'Francia',
      }),
      expect.objectContaining({
        city: 'Panamá',
        country: 'Panamá',
      }),
    ]))
  })

  it('reconoce ciudades sin tildes', () => {
    expect(searchCities('bogota')[0]).toMatchObject({
      city: 'Bogotá',
      country: 'Colombia',
    })
  })

  it('permite buscar por IATA', () => {
    expect(searchCities('BOG')[0]).toMatchObject({
      city: 'Bogotá',
      code: 'BOG',
    })
  })

  it('limita las sugerencias', () => {
    expect(searchCities('a').length).toBeLessThanOrEqual(8)
  })

  it('permite destinos no registrados', () => {
    expect(searchCities('zzzzzzzzz')).toEqual([])
  })
})
