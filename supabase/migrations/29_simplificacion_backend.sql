BEGIN;

-- 1. Simplificar el motor de alertas.
-- Conservar viajes, urgencias y bloqueo de concurrencia.

CREATE OR REPLACE FUNCTION private.ejecutar_motor_alertas()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_viajes INTEGER;
    v_urgentes INTEGER;
BEGIN
    IF NOT pg_try_advisory_xact_lock(
        17002601::BIGINT
    ) THEN
        RETURN jsonb_build_object(
            'estado', 'ejecucion_en_curso'
        );
    END IF;

    v_viajes :=
        private.generar_alertas_viajes();

    v_urgentes :=
        private.generar_alertas_urgentes();

    RETURN jsonb_build_object(
        'estado', 'completado',
        'alertas_documentales', 0,
        'alertas_viajes', v_viajes,
        'alertas_urgentes', v_urgentes,
        'total', v_viajes + v_urgentes
    );
END;
$function$;

-- 2. Retirar funciones obsoletas.
-- RESTRICT evita eliminar dependencias en cascada.

DROP FUNCTION public.listar_alertas_documentales(
    text, text, integer, integer
) RESTRICT;

DROP FUNCTION public.resumen_colaboradores()
RESTRICT;

DROP FUNCTION private.generar_alertas_documentales()
RESTRICT;

DROP FUNCTION private.notificar_documento(
    uuid,
    uuid,
    public.tipo_notificacion,
    text,
    text,
    text
) RESTRICT;

-- 3. Retirar el indice duplicado.

DROP INDEX public.notificaciones_destinatario_fecha_idx
RESTRICT;

COMMIT;
