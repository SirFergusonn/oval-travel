BEGIN;

DO $$
DECLARE
    v_definicion TEXT;
    v_original TEXT;
    v_reemplazo TEXT;
BEGIN

    SELECT pg_get_functiondef(
        'private.guardar_itinerario_base(uuid,bigint,jsonb,jsonb)'::regprocedure
    )
    INTO v_definicion;

    v_original := $fragmento$CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    v_asignacion->>'preferencia_asiento',$fragmento$;

    v_reemplazo := $fragmento$CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    (v_asignacion->>'equipaje_23kg')::BOOLEAN,
                    v_empleado.equipaje_23kg
                )
                ELSE FALSE END,

                CASE WHEN v_tipo = 'vuelo'
                THEN COALESCE(
                    v_asignacion->>'preferencia_asiento',$fragmento$;

    IF strpos(
        v_definicion,
        '(v_asignacion->>''equipaje_23kg'')::BOOLEAN'
    ) > 0 THEN

        RAISE NOTICE
            'La correccion ya se encuentra instalada';

        RETURN;

    END IF;

    IF (
        length(v_definicion) -
        length(
            replace(
                v_definicion,
                v_original,
                ''
            )
        )
    ) <> length(v_original) THEN

        RAISE EXCEPTION
            'No se encontro exactamente un fragmento compatible';

    END IF;

    EXECUTE replace(
        v_definicion,
        v_original,
        v_reemplazo
    );

    RAISE NOTICE
        'Correccion de equipaje de 23 kg aplicada';

END;
$$;

COMMIT;