BEGIN;

CREATE OR REPLACE FUNCTION private.avatar_usuario_elegible(
    p_usuario_id text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles p
        JOIN public.empleados e
          ON e.id = p.empleado_id
        JOIN auth.users u
          ON u.id = p.id
        WHERE p.id::text = p_usuario_id
          AND p.activo = TRUE
          AND e.activo = TRUE
          AND u.email_confirmed_at IS NOT NULL
          AND lower(trim(u.email)) = e.correo
    );
$$;

REVOKE ALL ON FUNCTION
    private.avatar_usuario_elegible(text)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    private.avatar_usuario_elegible(text)
TO authenticated;

ALTER POLICY oval_avatar_lectura
ON storage.objects
USING (
    bucket_id = 'avatares'
    AND private.empleado_actual() IS NOT NULL
    AND name = split_part(name, '/', 1) || '/avatar.jpg'
    AND private.avatar_usuario_elegible(
        split_part(name, '/', 1)
    )
);

CREATE OR REPLACE FUNCTION public.identidades_avatares(
    p_empleados uuid[]
)
RETURNS TABLE (
    empleado_id uuid,
    usuario_id uuid
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT e.id, p.id
    FROM public.empleados e
    JOIN public.profiles p
      ON p.empleado_id = e.id
    JOIN auth.users u
      ON u.id = p.id
    WHERE private.empleado_actual() IS NOT NULL
      AND e.id = ANY(p_empleados)
      AND e.activo = TRUE
      AND p.activo = TRUE
      AND u.email_confirmed_at IS NOT NULL
      AND lower(trim(u.email)) = e.correo;
$$;

REVOKE ALL ON FUNCTION
    public.identidades_avatares(uuid[])
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    public.identidades_avatares(uuid[])
TO authenticated;

COMMIT;
