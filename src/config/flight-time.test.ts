import { describe, expect, it } from 'vitest'
import {
  FLIGHT_HOURS,
  formatFlightHour,
  formatFlightPreference,
  buildFlightRange,
} from './flight-time'

describe('Flight time preferences', () => {
  it('provides 24 hourly options', () => {
    expect(FLIGHT_HOURS).toHaveLength(24)
    expect(FLIGHT_HOURS[0]).toBe('00:00')
    expect(FLIGHT_HOURS[23]).toBe('23:00')
  })

  it('formats midnight', () => {
    expect(formatFlightHour('00:00')).toBe('12:00 a. m.')
  })

  it('formats noon', () => {
    expect(formatFlightHour('12:00')).toBe('12:00 p. m.')
  })

  it('formats morning hours', () => {
    expect(formatFlightHour('07:00')).toBe('7:00 a. m.')
  })

  it('formats evening hours', () => {
    expect(formatFlightHour('19:00')).toBe('7:00 p. m.')
  })

  it('builds valid ranges', () => {
    expect(buildFlightRange('06:00', '09:00'))
      .toBe('06:00 - 09:00')
  })

  it('rejects inverted ranges', () => {
    expect(buildFlightRange('09:00', '06:00')).toBe('')
  })

  it('rejects identical hours', () => {
    expect(buildFlightRange('09:00', '09:00')).toBe('')
  })

  it('rejects incomplete ranges', () => {
    expect(buildFlightRange('09:00', '')).toBe('')
  })

  it('rejects invalid hours', () => {
    expect(buildFlightRange('25:00', '26:00')).toBe('')
  })

  it('formats complete ranges', () => {
    expect(formatFlightPreference('06:00 - 09:00'))
      .toBe('6:00 a. m. – 9:00 a. m.')
  })

  it('preserves historical preferences', () => {
    expect(formatFlightPreference('Mañana')).toBe('Mañana')
  })

  it('preserves empty preferences', () => {
    expect(formatFlightPreference('')).toBe('')
  })
})
