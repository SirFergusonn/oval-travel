export const FLIGHT_HOURS = Array.from(
  { length: 24 },
  (_, hour) => `${String(hour).padStart(2, '0')}:00`,
)

export function formatFlightHour(value: string): string {
  if (!/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(value)) {
    return value
  }

  const [hour, minute] = value.split(':').map(Number)

  return `${hour % 12 || 12}:${String(minute).padStart(2, '0')} ${
    hour < 12 ? 'a. m.' : 'p. m.'
  }`
}

export function formatFlightPreference(value: string): string {
  return value
    .split(' - ')
    .map(formatFlightHour)
    .join(' – ')
}

export function buildFlightRange(
  from: string,
  to: string,
): string {
  if (
    !FLIGHT_HOURS.includes(from) ||
    !FLIGHT_HOURS.includes(to) ||
    from >= to
  ) {
    return ''
  }

  return `${from} - ${to}`
}
