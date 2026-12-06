BEGIN;

DO $$
DECLARE
    v_sql TEXT;
    v_patron TEXT;
BEGIN
    SELECT pg_get_functiondef(
        'public.detalle_solicitud(uuid)'::regprocedure
    ) INTO v_sql;

    IF strpos(v_sql, 'THEN v.observaciones') = 0 THEN

        v_patron := $p$'nombre',[[:space:]]*e\.nombre,$p$;

        IF regexp_count(v_sql, v_patron) <> 1 THEN
            RAISE EXCEPTION 'Fragmento de viajeros no compatible';
        END IF;

        v_sql := regexp_replace(
            v_sql,
            v_patron,
            $r$'nombre', e.nombre,
                'observaciones',
                    CASE
                        WHEN v_es_solicitante
                          OR v_es_gestor
                          OR v.empleado_id = v_empleado_id
                        THEN v.observaciones
                        ELSE NULL
                    END,$r$
        );

    END IF;

    IF strpos(v_sql, 'THEN sv.observaciones') = 0 THEN

        v_patron := $p$'preferencia_asiento',[[:space:]]*sv\.preferencia_asiento,$p$;

        IF regexp_count(v_sql, v_patron) <> 1 THEN
            RAISE EXCEPTION 'Fragmento de asignaciones no compatible';
        END IF;

        v_sql := regexp_replace(
            v_sql,
            v_patron,
            $r$'preferencia_asiento',
                    sv.preferencia_asiento,
                'observaciones',
                    CASE
                        WHEN v_es_solicitante
                          OR v_es_gestor
                          OR v.empleado_id = v_empleado_id
                        THEN sv.observaciones
                        ELSE NULL
                    END,$r$
        );

    END IF;

    EXECUTE v_sql;
END;
$$;

COMMIT;
