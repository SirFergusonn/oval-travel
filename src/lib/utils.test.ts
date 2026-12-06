import { describe, expect, it, vi } from 'vitest'
import { createId } from './utils'

const uuidV4 =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/

describe('createId', () => {
  it('genera un UUID v4 válido', () => {
    expect(createId()).toMatch(uuidV4)
  })

  it('genera identificadores diferentes', () => {
    const ids = Array.from({ length: 100 }, () => createId())
    expect(new Set(ids).size).toBe(100)
  })

  it('funciona sin randomUUID, como en HTTP local', () => {
    const original = globalThis.crypto

    vi.stubGlobal('crypto', {
      getRandomValues: original.getRandomValues.bind(original),
    })

    try {
      expect(createId()).toMatch(uuidV4)
      expect(createId()).not.toBe(createId())
    } finally {
      vi.unstubAllGlobals()
    }
  })
})
