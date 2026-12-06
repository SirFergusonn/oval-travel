BEGIN;

CREATE OR REPLACE FUNCTION public.guardar_borrador_completo(
    p_solicitud_id UUID,
    p_version BIGINT,
    p_proyecto_id UUID,
    p_tipo_itinerario public.tipo_itinerario,
    p_comentarios TEXT,
    p_viajeros JSONB,
    p_servicios JSONB
)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_solicitud public.solicitudes;
BEGIN
    v_solicitud := public.guardar_datos_borrador(
        p_solicitud_id,
        p_version,
        p_proyecto_id,
        p_tipo_itinerario,
        p_comentarios
    );

    v_solicitud := public.guardar_itinerario(
        p_solicitud_id,
        v_solicitud.version,
        p_viajeros,
        p_servicios
    );

    RETURN v_solicitud;
END;
$$;

REVOKE ALL ON FUNCTION public.guardar_borrador_completo(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB
) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.guardar_borrador_completo(
    UUID, BIGINT, UUID, public.tipo_itinerario,
    TEXT, JSONB, JSONB
) TO authenticated;

COMMIT;
