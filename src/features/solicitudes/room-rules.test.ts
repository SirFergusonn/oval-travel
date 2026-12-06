import { describe, expect, it } from 'vitest'
import { suggestedRooms } from './room-rules'

describe('Distribución de habitaciones', () => {
  it.each([
    ['Individual', 1, 1],
    ['Individual', 4, 4],
    ['Doble', 2, 1],
    ['Doble', 3, 2],
    ['Doble', 4, 2],
    ['Twin', 2, 1],
    ['Twin', 5, 3],
    ['Suite', 2, 2],
    ['Individual', 0, 1],
  ])('%s con %i viajeros requiere %i habitaciones',
    (type, travelers, expected) => {
      expect(suggestedRooms(type, travelers)).toBe(expected)
    },
  )
})
