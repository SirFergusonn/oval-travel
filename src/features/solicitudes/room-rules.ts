export function suggestedRooms(
  roomType: string,
  travelers: number,
): number {
  const capacity = ['Doble', 'Twin'].includes(roomType) ? 2 : 1

  return Math.max(1, Math.ceil(travelers / capacity))
}
