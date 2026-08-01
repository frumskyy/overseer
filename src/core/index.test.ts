import { describe, expect, it } from 'vitest'
import { identity } from './index'

describe('identity', () => {
  it('returns the value it was given', () => {
    expect(identity(1)).toBe(1)
  })
})
