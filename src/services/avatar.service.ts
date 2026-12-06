import { supabase } from '../lib/supabase'

const BUCKET = 'avatares'

function path(userId: string) {
  return `${userId}/avatar.jpg`
}

async function compress(file: File): Promise<Blob> {
  if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.type)) {
    throw new Error('Selecciona una imagen JPG, PNG o WebP.')
  }

  if (file.size > 10 * 1024 * 1024) {
    throw new Error('La imagen original no puede superar 10 MB.')
  }

  const bitmap = await createImageBitmap(file)

  try {
    const canvas = document.createElement('canvas')
    canvas.width = 256
    canvas.height = 256

    const ctx = canvas.getContext('2d')

    if (!ctx) {
      throw new Error('No se pudo procesar la imagen.')
    }

    const side = Math.min(bitmap.width, bitmap.height)

    ctx.fillStyle = '#FFFFFF'
    ctx.fillRect(0, 0, 256, 256)

    ctx.drawImage(
      bitmap,
      (bitmap.width - side) / 2,
      (bitmap.height - side) / 2,
      side,
      side,
      0,
      0,
      256,
      256
    )

    return await new Promise<Blob>((resolve, reject) => {
      canvas.toBlob(
        blob => {
          if (blob && blob.size <= 512000) {
            resolve(blob)
          } else {
            reject(new Error('No se pudo comprimir la fotografía.'))
          }
        },
        'image/jpeg',
        0.85
      )
    })
  } finally {
    bitmap.close()
  }
}

export const avatarService = {
  async identidades(empleados: string[]) {
    if (!empleados.length) return []

    const { data, error } = await supabase.rpc(
      'identidades_avatares',
      { p_empleados: empleados },
    )

    if (error) throw error
    return data ?? []
  },

  async obtener(userId: string) {
    const { data, error } = await supabase.storage
      .from(BUCKET)
      .list(userId, { search: 'avatar.jpg', limit: 10 })

    if (error) throw error

    if (!data.some(file => file.name === 'avatar.jpg')) {
      return null
    }

    const result = await supabase.storage
      .from(BUCKET)
      .createSignedUrl(path(userId), 3600)

    if (result.error) throw result.error

    return result.data.signedUrl
  },

  async subir(userId: string, file: File) {
    const image = await compress(file)

    const { error } = await supabase.storage
      .from(BUCKET)
      .upload(path(userId), image, {
        upsert: true,
        contentType: 'image/jpeg',
        cacheControl: '0',
      })

    if (error) throw error
  },

  async eliminar(userId: string) {
    const { error } = await supabase.storage
      .from(BUCKET)
      .remove([path(userId)])

    if (error) throw error
  },
}
