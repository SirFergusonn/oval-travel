BEGIN;

-- OVAL TRAVEL
-- 04_schema_control.sql
-- Historial, notificaciones e importaciones

-- =========================================
-- 1. TIPOS DE DATOS
-- =========================================

CREATE TYPE public.tipo_evento_solicitud AS ENUM (
    'creacion',
    'duplicacion',
    'envio',
    'edicion',
    'asignacion',
    'reasignacion',
    'inicio_gestion',
    'reserva_registrada',
    'reserva_modificada',
    'reserva_cancelada',
    'servicio_cancelado',
    'confirmacion',
    'cancelacion',
    'movimiento_financiero',
    'adjunto_agregado',
    'adjunto_retirado'
);

CREATE TYPE public.tipo_notificacion AS ENUM (
    'nueva_solicitud',
    'solicitud_asignada',
    'solicitud_confirmada',
    'solicitud_modificada',
    'solicitud_cancelada',
    'viaje_proximo',
    'documento_por_vencer',
    'documento_vencido',
    'solicitud_urgente'
);

CREATE TYPE public.tipo_importacion AS ENUM (
    'colaboradores',
    'proyectos'
);

CREATE TYPE public.estado_importacion AS ENUM (
    'validada',
    'aplicada',
    'rechazada',
    'cancelada',
    'fallida'
);

-- =========================================
-- 2. HISTORIAL DE SOLICITUDES
-- =========================================

CREATE TABLE public.historial_solicitudes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL
        REFERENCES public.solicitudes(id),

    actor_id UUID
        REFERENCES public.profiles(id),

    evento public.tipo_evento_solicitud
        NOT NULL,

    estado_anterior public.estado_solicitud,

    estado_nuevo public.estado_solicitud,

    descripcion TEXT NOT NULL,

    -- Informacion tecnica para auditoria.
    datos_anteriores JSONB,

    datos_nuevos JSONB,

    -- Identifica eventos administrativos.
    solo_administrativo BOOLEAN
        NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    CHECK (
        length(trim(descripcion)) > 0
    ),

    CHECK (
        evento <> 'movimiento_financiero'
        OR solo_administrativo = TRUE
    )
);

-- =========================================
-- 3. NOTIFICACIONES INTERNAS
-- =========================================

CREATE TABLE public.notificaciones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    destinatario_id UUID NOT NULL
        REFERENCES public.profiles(id),

    solicitud_id UUID
        REFERENCES public.solicitudes(id),

    documento_id UUID
        REFERENCES public.documentos_viaje(id),

    tipo public.tipo_notificacion
        NOT NULL,

    titulo TEXT NOT NULL,

    mensaje TEXT NOT NULL,

    -- Identificador para evitar duplicados.
    clave_evento TEXT NOT NULL,

    leida_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (
        destinatario_id,
        clave_evento
    ),

    CHECK (
        length(trim(titulo)) > 0
    ),

    CHECK (
        length(trim(mensaje)) > 0
    ),

    CHECK (
        length(trim(clave_evento)) > 0
    ),

    CHECK (
        tipo NOT IN (
            'documento_por_vencer',
            'documento_vencido'
        )
        OR documento_id IS NOT NULL
    ),

    CHECK (
        tipo IN (
            'documento_por_vencer',
            'documento_vencido'
        )
        OR solicitud_id IS NOT NULL
    )
);

-- =========================================
-- 4. HISTORIAL DE IMPORTACIONES
-- =========================================

CREATE TABLE public.historial_importaciones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tipo public.tipo_importacion
        NOT NULL,

    estado public.estado_importacion
        NOT NULL DEFAULT 'validada',

    nombre_archivo TEXT NOT NULL,

    -- Huella del archivo para trazabilidad.
    hash_archivo TEXT,

    importado_por UUID NOT NULL
        REFERENCES public.profiles(id),

    total_registros INTEGER
        NOT NULL DEFAULT 0,

    registros_validos INTEGER
        NOT NULL DEFAULT 0,

    registros_nuevos INTEGER
        NOT NULL DEFAULT 0,

    registros_actualizados INTEGER
        NOT NULL DEFAULT 0,

    registros_sin_cambios INTEGER
        NOT NULL DEFAULT 0,

    registros_reactivados INTEGER
        NOT NULL DEFAULT 0,

    registros_por_desactivar INTEGER
        NOT NULL DEFAULT 0,

    registros_desactivados INTEGER
        NOT NULL DEFAULT 0,

    registros_con_error INTEGER
        NOT NULL DEFAULT 0,

    desactivacion_confirmada BOOLEAN
        NOT NULL DEFAULT FALSE,

    -- Resumen sin datos personales completos.
    resumen JSONB NOT NULL
        DEFAULT '{}'::jsonb,

    errores JSONB NOT NULL
        DEFAULT '[]'::jsonb,

    aplicada_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    CHECK (
        length(trim(nombre_archivo)) > 0
    ),

    CHECK (
        total_registros >= 0
        AND registros_validos >= 0
        AND registros_nuevos >= 0
        AND registros_actualizados >= 0
        AND registros_sin_cambios >= 0
        AND registros_reactivados >= 0
        AND registros_por_desactivar >= 0
        AND registros_desactivados >= 0
        AND registros_con_error >= 0
    ),

    CHECK (
        registros_validos
        + registros_con_error
        = total_registros
    ),

    CHECK (
        registros_nuevos
        + registros_actualizados
        + registros_sin_cambios
        + registros_reactivados
        = registros_validos
    ),

    CHECK (
        registros_desactivados
        <= registros_por_desactivar
    ),

    CHECK (
        registros_desactivados = 0
        OR desactivacion_confirmada = TRUE
    ),

    CHECK (
        estado <> 'aplicada'
        OR (
            aplicada_at IS NOT NULL
            AND registros_con_error = 0
        )
    ),

    CHECK (
        jsonb_typeof(resumen) = 'object'
    ),

    CHECK (
        jsonb_typeof(errores) = 'array'
    )
);

-- =========================================
-- 5. INDICES
-- =========================================

CREATE INDEX historial_solicitud_fecha_idx
ON public.historial_solicitudes (
    solicitud_id,
    created_at DESC
);

CREATE INDEX historial_actor_idx
ON public.historial_solicitudes (
    actor_id
);

CREATE INDEX notificaciones_destinatario_idx
ON public.notificaciones (
    destinatario_id,
    created_at DESC
);

CREATE INDEX notificaciones_no_leidas_idx
ON public.notificaciones (
    destinatario_id,
    created_at DESC
)
WHERE leida_at IS NULL;

CREATE INDEX notificaciones_solicitud_idx
ON public.notificaciones (
    solicitud_id
);

CREATE INDEX notificaciones_documento_idx
ON public.notificaciones (
    documento_id
);

CREATE INDEX importaciones_tipo_fecha_idx
ON public.historial_importaciones (
    tipo,
    created_at DESC
);

-- =========================================
-- 6. SEGURIDAD PREVENTIVA
-- =========================================

ALTER TABLE public.historial_solicitudes
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.notificaciones
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.historial_importaciones
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    public.historial_solicitudes,
    public.notificaciones,
    public.historial_importaciones
FROM PUBLIC, anon, authenticated;

COMMIT;