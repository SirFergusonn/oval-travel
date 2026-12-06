import { useState } from 'react'
import { useAvatar } from './useAvatar'

export function UserAvatar({
  userId,
  name,
  className = 'w-9 h-9',
}: {
  userId?: string
  name: string
  className?: string
}) {
  const { data: photo } = useAvatar(userId)
  const [failedUrl, setFailedUrl] = useState('')

  const initials = name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map(word => word[0] || '')
    .join('')
    .toUpperCase()

  return (
    <span
      className={`relative inline-flex shrink-0 items-center justify-center overflow-hidden rounded-full bg-[#113468] text-white font-semibold ${className}`}
    >
      {photo && photo !== failedUrl ? (
        <img
          src={photo}
          alt={`Foto de ${name}`}
          className="absolute inset-0 h-full w-full object-cover"
          onError={() => setFailedUrl(photo)}
        />
      ) : (
        initials || 'U'
      )}
    </span>
  )
}
