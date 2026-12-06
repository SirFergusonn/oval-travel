BEGIN;

INSERT INTO storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
VALUES (
    'avatares',
    'avatares',
    false,
    512000,
    ARRAY['image/jpeg']::text[]
);

CREATE POLICY oval_avatar_lectura
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'avatares'
    AND name = auth.uid()::text || '/avatar.jpg'
    AND private.empleado_actual() IS NOT NULL
);

CREATE POLICY oval_avatar_carga
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'avatares'
    AND name = auth.uid()::text || '/avatar.jpg'
    AND private.empleado_actual() IS NOT NULL
);

CREATE POLICY oval_avatar_actualizacion
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'avatares'
    AND name = auth.uid()::text || '/avatar.jpg'
    AND private.empleado_actual() IS NOT NULL
)
WITH CHECK (
    bucket_id = 'avatares'
    AND name = auth.uid()::text || '/avatar.jpg'
    AND private.empleado_actual() IS NOT NULL
);

CREATE POLICY oval_avatar_eliminacion
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'avatares'
    AND name = auth.uid()::text || '/avatar.jpg'
    AND private.empleado_actual() IS NOT NULL
);

COMMIT;
