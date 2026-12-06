BEGIN;

DO $$
BEGIN

    IF (
        SELECT count(*)
        FROM public.profiles p
        JOIN public.empleados e
            ON e.id = p.empleado_id
        JOIN auth.users u
            ON u.id = p.id
        WHERE e.correo IN (
            'admin@oval-travel.example',
            'gestor@oval-travel.example',
            'consultor01@oval-travel.example',
            'consultor02@oval-travel.example',
            'consultor03@oval-travel.example'
        )
        AND e.activo
        AND p.activo
        AND u.email_confirmed_at IS NOT NULL
        AND lower(u.email) = e.correo
    ) <> 5 THEN

        RAISE EXCEPTION
            'Las cinco cuentas QA deben estar activas y confirmadas';

    END IF;

END;
$$;

UPDATE public.profiles p
SET rol = 'administrador'
FROM public.empleados e
WHERE e.id = p.empleado_id
AND e.correo = 'admin@oval-travel.example';

UPDATE public.profiles p
SET rol = 'gestor'
FROM public.empleados e
WHERE e.id = p.empleado_id
AND e.correo = 'gestor@oval-travel.example';

COMMIT;