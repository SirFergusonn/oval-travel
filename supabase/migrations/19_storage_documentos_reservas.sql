BEGIN;

-- OVAL TRAVEL
-- 19_storage_documentos_reservas.sql

-- =========================================
-- 1. BUCKET PRIVADO
-- =========================================

INSERT INTO storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
VALUES (
    'reservas-privadas',
    'reservas-privadas',
    FALSE,
    20971520,
    ARRAY['application/pdf']::TEXT[]
)
ON CONFLICT (id)
DO UPDATE SET
    public = FALSE,
    file_size_limit = 20971520,
    allowed_mime_types =
        ARRAY['application/pdf']::TEXT[];

-- =========================================
-- 2. CONTROL DEL CICLO DE VIDA
-- =========================================

ALTER TABLE public.adjuntos

ADD COLUMN IF NOT EXISTS estado_archivo TEXT
    NOT NULL DEFAULT 'disponible',

ADD COLUMN IF NOT EXISTS retirado_at
    TIMESTAMPTZ,

ADD COLUMN IF NOT EXISTS retirado_por UUID
    REFERENCES public.profiles(id),

ADD COLUMN IF NOT EXISTS motivo_retiro TEXT;

ALTER TABLE public.adjuntos

ADD CONSTRAINT adjuntos_estado_archivo_valido

CHECK (
    estado_archivo IN (
        'pendiente',
        'disponible',
        'retirado'
    )
);

ALTER TABLE public.adjuntos

ADD CONSTRAINT adjuntos_retiro_consistente

CHECK (

    (
        estado_archivo <> 'retirado'

        AND retirado_at IS NULL

        AND retirado_por IS NULL

        AND motivo_retiro IS NULL
    )

    OR

    (
        estado_archivo = 'retirado'

        AND retirado_at IS NOT NULL

        AND retirado_por IS NOT NULL

        AND NULLIF(
            trim(motivo_retiro),
            ''
        ) IS NOT NULL
    )

);

CREATE INDEX IF NOT EXISTS adjuntos_reserva_estado_idx

ON public.adjuntos (
    reserva_id,
    estado_archivo
);

-- =========================================
-- 3. AUTORIZACION DE ARCHIVOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.puede_acceder_archivo_reserva(

    p_ruta TEXT,
    p_operacion TEXT

)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$

    SELECT

        private.es_gestor()

        AND EXISTS (

            SELECT 1

            FROM public.adjuntos a

            JOIN public.reservas r

              ON r.id = a.reserva_id

            WHERE a.ruta_storage = p_ruta

              AND private.puede_ver_solicitud(
                  r.solicitud_id
              )

              AND (

                  (
                      p_operacion = 'lectura'

                      AND a.estado_archivo =
                          'disponible'
                  )

                  OR

                  (
                      p_operacion = 'carga'

                      AND a.estado_archivo =
                          'pendiente'

                      AND a.subido_por =
                          auth.uid()

                      AND NOT r.cancelada
                  )

                  OR

                  (
                      p_operacion = 'eliminacion'

                      AND a.estado_archivo =
                          'retirado'
                  )

              )

        );

$$;

-- =========================================
-- 4. POLITICAS DE STORAGE
-- =========================================

DROP POLICY IF EXISTS oval_reservas_lectura
ON storage.objects;

CREATE POLICY oval_reservas_lectura

ON storage.objects

FOR SELECT

TO authenticated

USING (

    bucket_id = 'reservas-privadas'

    AND private.puede_acceder_archivo_reserva(
        name,
        'lectura'
    )

);

DROP POLICY IF EXISTS oval_reservas_carga
ON storage.objects;

CREATE POLICY oval_reservas_carga

ON storage.objects

FOR INSERT

TO authenticated

WITH CHECK (

    bucket_id = 'reservas-privadas'

    AND private.puede_acceder_archivo_reserva(
        name,
        'carga'
    )

);

-- No se permite UPDATE de archivos.
-- Cada nueva version usa una ruta distinta.
-- El retiro se realiza primero en la base
-- de datos, conservando la auditoria.

-- =========================================
-- 5. PREPARAR CARGA DE PDF
-- =========================================

CREATE OR REPLACE FUNCTION
public.preparar_adjunto_reserva(

    p_reserva_id UUID,
    p_nombre_archivo TEXT,
    p_tamano_bytes BIGINT

)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_reserva public.reservas%ROWTYPE;

    v_adjunto_id UUID;

    v_ruta TEXT;

    v_nombre TEXT;

BEGIN

    PERFORM private.exigir_gestor();

    v_nombre :=
        NULLIF(trim(p_nombre_archivo), '');

    IF v_nombre IS NULL

       OR length(v_nombre) > 250

       OR lower(v_nombre) NOT LIKE '%.pdf'

       OR strpos(v_nombre, '/') > 0

       OR strpos(v_nombre, chr(92)) > 0

       OR v_nombre ~ '[[:cntrl:]]'

    THEN

        RAISE EXCEPTION
            'Nombre de archivo PDF invalido';

    END IF;

    IF p_tamano_bytes IS NULL

       OR p_tamano_bytes <= 0

       OR p_tamano_bytes > 20971520

    THEN

        RAISE EXCEPTION
            'El archivo supera el tamano permitido';

    END IF;

    SELECT *

    INTO v_reserva

    FROM public.reservas

    WHERE id = p_reserva_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Reserva no disponible';

    END IF;

    IF NOT private.puede_ver_solicitud(
        v_reserva.solicitud_id
    ) THEN

        RAISE EXCEPTION
            'Acceso no autorizado'

            USING ERRCODE = '42501';

    END IF;

    IF v_reserva.cancelada THEN

        RAISE EXCEPTION
            'La reserva se encuentra cancelada';

    END IF;

    IF v_reserva.tipo NOT IN (
        'vuelo',
        'hotel'
    ) THEN

        RAISE EXCEPTION
            'Esta reserva no admite documentos';

    END IF;

    v_adjunto_id :=
        gen_random_uuid();

    v_ruta :=

        v_reserva.solicitud_id::TEXT

        || '/' ||

        v_reserva.id::TEXT

        || '/' ||

        v_adjunto_id::TEXT

        || '.pdf';

    INSERT INTO public.adjuntos (

        id,
        reserva_id,
        tipo,
        nombre_archivo,
        ruta_storage,
        mime_type,
        tamano_bytes,
        subido_por,
        estado_archivo

    )

    VALUES (

        v_adjunto_id,
        v_reserva.id,
        v_reserva.tipo,
        v_nombre,
        v_ruta,
        'application/pdf',
        p_tamano_bytes,
        auth.uid(),
        'pendiente'

    );

    RETURN jsonb_build_object(

        'adjunto_id', v_adjunto_id,

        'bucket', 'reservas-privadas',

        'ruta_storage', v_ruta,

        'estado', 'pendiente'

    );

END;
$$;

-- =========================================
-- 6. CONFIRMAR CARGA
-- =========================================

CREATE OR REPLACE FUNCTION
public.confirmar_adjunto_reserva(

    p_adjunto_id UUID

)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_adjunto public.adjuntos%ROWTYPE;

    v_reserva public.reservas%ROWTYPE;

    v_metadata JSONB;

    v_reserva_id UUID;

BEGIN

    PERFORM private.exigir_gestor();

    SELECT reserva_id

    INTO v_reserva_id

    FROM public.adjuntos

    WHERE id = p_adjunto_id;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    SELECT *

    INTO v_reserva

    FROM public.reservas

    WHERE id = v_reserva_id

    FOR UPDATE;

    SELECT *

    INTO v_adjunto

    FROM public.adjuntos

    WHERE id = p_adjunto_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    IF v_adjunto.subido_por <> auth.uid()

       OR NOT private.puede_ver_solicitud(
           v_reserva.solicitud_id
       )

    THEN

        RAISE EXCEPTION
            'Acceso no autorizado'

            USING ERRCODE = '42501';

    END IF;

    IF v_adjunto.estado_archivo =
        'disponible'

    THEN

        RETURN jsonb_build_object(
            'adjunto_id', v_adjunto.id,
            'estado', 'disponible'
        );

    END IF;

    IF v_adjunto.estado_archivo <>
        'pendiente'

       OR v_reserva.cancelada

    THEN

        RAISE EXCEPTION
            'El documento no puede confirmarse';

    END IF;

    SELECT o.metadata

    INTO v_metadata

    FROM storage.objects o

    WHERE o.bucket_id =
        'reservas-privadas'

      AND o.name =
          v_adjunto.ruta_storage;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'El archivo todavia no se encuentra almacenado';

    END IF;

    IF v_metadata->>'mimetype'

        IS DISTINCT FROM 'application/pdf'

    THEN

        RAISE EXCEPTION
            'Tipo de archivo no permitido';

    END IF;

    IF (v_metadata->>'size')::BIGINT

        IS DISTINCT FROM
            v_adjunto.tamano_bytes

    THEN

        RAISE EXCEPTION
            'El tamano del archivo no coincide';

    END IF;

    UPDATE public.adjuntos

    SET estado_archivo = 'disponible'

    WHERE id = p_adjunto_id;

    PERFORM private.registrar_evento(

        v_reserva.solicitud_id,

        'adjunto_agregado',

        'Documento PDF incorporado a la reserva',

        NULL,

        NULL,

        TRUE,

        NULL,

        jsonb_build_object(
            'adjunto_id', v_adjunto.id,
            'reserva_id', v_reserva.id
        )

    );

    RETURN jsonb_build_object(

        'adjunto_id', v_adjunto.id,

        'estado', 'disponible'

    );

END;
$$;

-- =========================================
-- 7. CONSULTAR DOCUMENTOS DE RESERVA
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_adjuntos_reserva(

    p_reserva_id UUID

)
RETURNS TABLE (

    adjunto_id UUID,

    nombre_archivo TEXT,

    ruta_storage TEXT,

    mime_type TEXT,

    tamano_bytes BIGINT,

    subido_por UUID,

    created_at TIMESTAMPTZ

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    IF NOT EXISTS (

        SELECT 1

        FROM public.reservas r

        WHERE r.id = p_reserva_id

          AND private.puede_ver_solicitud(
              r.solicitud_id
          )

    ) THEN

        RAISE EXCEPTION
            'Reserva no disponible'

            USING ERRCODE = '42501';

    END IF;

    RETURN QUERY

    SELECT

        a.id,

        a.nombre_archivo,

        a.ruta_storage,

        a.mime_type,

        a.tamano_bytes,

        a.subido_por,

        a.created_at

    FROM public.adjuntos a

    WHERE a.reserva_id = p_reserva_id

      AND a.estado_archivo =
          'disponible'

    ORDER BY

        a.created_at DESC,

        a.id;

END;
$$;

-- =========================================
-- 8. RETIRAR DOCUMENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.retirar_adjunto_reserva(

    p_adjunto_id UUID,
    p_motivo TEXT

)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_adjunto public.adjuntos%ROWTYPE;

    v_reserva public.reservas%ROWTYPE;

    v_reserva_id UUID;

    v_motivo TEXT;

BEGIN

    PERFORM private.exigir_gestor();

    v_motivo :=
        NULLIF(trim(p_motivo), '');

    IF v_motivo IS NULL

       OR length(v_motivo) > 2000

    THEN

        RAISE EXCEPTION
            'Indica un motivo de retiro valido';

    END IF;

    SELECT reserva_id

    INTO v_reserva_id

    FROM public.adjuntos

    WHERE id = p_adjunto_id;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    SELECT *

    INTO v_reserva

    FROM public.reservas

    WHERE id = v_reserva_id

    FOR UPDATE;

    SELECT *

    INTO v_adjunto

    FROM public.adjuntos

    WHERE id = p_adjunto_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    IF NOT private.puede_ver_solicitud(
        v_reserva.solicitud_id
    ) THEN

        RAISE EXCEPTION
            'Acceso no autorizado'

            USING ERRCODE = '42501';

    END IF;

    IF v_adjunto.estado_archivo =
        'retirado'

    THEN

        RETURN;

    END IF;

    UPDATE public.adjuntos

    SET

        estado_archivo = 'retirado',

        retirado_at = now(),

        retirado_por = auth.uid(),

        motivo_retiro = v_motivo

    WHERE id = p_adjunto_id;

    PERFORM private.registrar_evento(

        v_reserva.solicitud_id,

        'adjunto_retirado',

        'Documento retirado de la reserva',

        NULL,

        NULL,

        TRUE,

        jsonb_build_object(
            'adjunto_id', v_adjunto.id,
            'estado', v_adjunto.estado_archivo
        ),

        jsonb_build_object(
            'estado', 'retirado',
            'motivo', v_motivo
        )

    );

END;
$$;

-- =========================================
-- 9. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION

    private.puede_acceder_archivo_reserva(
        TEXT, TEXT
    )

FROM PUBLIC, anon, authenticated;

-- Storage requiere ejecutar esta funcion
-- para evaluar sus politicas RLS.

GRANT EXECUTE ON FUNCTION

    private.puede_acceder_archivo_reserva(
        TEXT, TEXT
    )

TO authenticated;

REVOKE ALL ON FUNCTION

    public.preparar_adjunto_reserva(
        UUID, TEXT, BIGINT
    ),

    public.confirmar_adjunto_reserva(
        UUID
    ),

    public.listar_adjuntos_reserva(
        UUID
    ),

    public.retirar_adjunto_reserva(
        UUID, TEXT
    )

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.preparar_adjunto_reserva(
        UUID, TEXT, BIGINT
    ),

    public.confirmar_adjunto_reserva(
        UUID
    ),

    public.listar_adjuntos_reserva(
        UUID
    ),

    public.retirar_adjunto_reserva(
        UUID, TEXT
    )

TO authenticated;

COMMIT;