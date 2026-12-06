BEGIN;

ALTER TABLE public.servicios
ADD COLUMN numero_vuelo_sugerido TEXT;

COMMENT ON COLUMN public.servicios.numero_vuelo_sugerido IS
'Referencia opcional indicada por el consultor. No constituye una reserva confirmada.';

ALTER TABLE public.servicios
ADD CONSTRAINT servicios_vuelo_sugerido_valido
CHECK (
    numero_vuelo_sugerido IS NULL
    OR (
        tipo = 'vuelo'
        AND char_length(numero_vuelo_sugerido) BETWEEN 1 AND 20
    )
);

DO $migration$
DECLARE
    v_sql TEXT;
    v_original TEXT;
    v_function REGPROCEDURE;
BEGIN
    -- 1. Guardado del itinerario.
    v_function :=
        'private.guardar_itinerario_base(uuid,bigint,jsonb,jsonb)'::regprocedure;

    v_sql := pg_get_functiondef(v_function);
    v_original := v_sql;

    IF strpos(v_sql, 'numero_vuelo,') = 0
       OR strpos(v_sql, $p$NULLIF(trim(v_servicio->>'numero_vuelo'), ''),$p$) = 0
       OR strpos(v_sql, 'numero_vuelo = EXCLUDED.numero_vuelo,') = 0
    THEN
        RAISE EXCEPTION 'La funcion de guardado no coincide con la version esperada';
    END IF;

    v_sql := replace(
        v_sql,
        E'\n            numero_vuelo,',
        E'\n            numero_vuelo, numero_vuelo_sugerido,'
    );

    v_sql := replace(
        v_sql,
        $p$NULLIF(trim(v_servicio->>'numero_vuelo'), ''),$p$,
        $p$NULLIF(trim(v_servicio->>'numero_vuelo'), ''),
        CASE WHEN v_tipo = 'vuelo'
            THEN upper(NULLIF(trim(v_servicio->>'numero_vuelo_sugerido'), ''))
            ELSE NULL
        END,$p$
    );

    v_sql := replace(
        v_sql,
        'numero_vuelo = EXCLUDED.numero_vuelo,',
        'numero_vuelo = EXCLUDED.numero_vuelo,
         numero_vuelo_sugerido = EXCLUDED.numero_vuelo_sugerido,'
    );

    IF v_sql = v_original THEN
        RAISE EXCEPTION 'No se modifico la funcion de guardado';
    END IF;

    EXECUTE v_sql;

    -- 2. Consulta de servicios visibles.
    v_function :=
        'private.detalle_servicios_visibles(uuid)'::regprocedure;

    v_sql := pg_get_functiondef(v_function);

    IF strpos(v_sql, 'se.numero_vuelo,') = 0 THEN
        RAISE EXCEPTION 'La consulta de servicios no coincide';
    END IF;

    v_sql := replace(
        v_sql,
        'se.numero_vuelo,',
        'se.numero_vuelo,
         ''numero_vuelo_sugerido'', se.numero_vuelo_sugerido,'
    );

    EXECUTE v_sql;

    -- 3. Duplicacion de solicitudes.
    v_function :=
        'public.duplicar_solicitud(uuid,uuid)'::regprocedure;

    v_sql := pg_get_functiondef(v_function);

    IF strpos(v_sql, 'v_servicio.numero_vuelo := NULL;') = 0 THEN
        RAISE EXCEPTION 'La funcion de duplicacion no coincide';
    END IF;

    v_sql := replace(
        v_sql,
        'v_servicio.numero_vuelo := NULL;',
        'v_servicio.numero_vuelo := NULL;
         v_servicio.numero_vuelo_sugerido := NULL;'
    );

    EXECUTE v_sql;
END;
$migration$;

NOTIFY pgrst, 'reload schema';

COMMIT;
