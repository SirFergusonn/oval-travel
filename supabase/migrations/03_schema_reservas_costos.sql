BEGIN;

-- OVAL TRAVEL
-- 03_schema_reservas_costos.sql
-- Reservas, adjuntos y movimientos financieros

-- =========================================
-- 1. TIPOS DE DATOS
-- =========================================

CREATE TYPE public.tipo_movimiento_costo AS ENUM (
    'compra',
    'devolucion',
    'penalidad',
    'ajuste'
);

-- =========================================
-- 2. RESERVAS
-- =========================================

CREATE TABLE public.reservas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL
        REFERENCES public.solicitudes(id),

    tipo public.tipo_servicio NOT NULL,

    proveedor TEXT,

    localizador TEXT,

    fecha_reserva DATE,

    tarifa_corporativa BOOLEAN,

    instrucciones TEXT,

    observaciones_administrativas TEXT,

    registrada_por UUID NOT NULL
        REFERENCES public.profiles(id),

    cancelada BOOLEAN NOT NULL DEFAULT FALSE,

    cancelada_at TIMESTAMPTZ,

    motivo_cancelacion TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (solicitud_id, id),

    UNIQUE (solicitud_id, id, tipo),

    UNIQUE (id, tipo),

    CHECK (
        tipo <> 'traslado'
        OR tarifa_corporativa IS NULL
    ),

    CHECK (
        NOT cancelada
        OR (
            cancelada_at IS NOT NULL
            AND motivo_cancelacion IS NOT NULL
        )
    )
);

-- =========================================
-- 3. RELACION ENTRE RESERVAS Y SERVICIOS
-- =========================================

-- Garantiza que el servicio y la reserva
-- pertenezcan a la misma solicitud
-- y correspondan al mismo tipo.

ALTER TABLE public.servicios
ADD CONSTRAINT servicios_solicitud_id_tipo_unique
UNIQUE (solicitud_id, id, tipo);

CREATE TABLE public.reserva_servicios (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL,

    reserva_id UUID NOT NULL,

    servicio_id UUID NOT NULL,

    tipo public.tipo_servicio NOT NULL,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (
        reserva_id,
        servicio_id
    ),

    FOREIGN KEY (
        solicitud_id,
        reserva_id,
        tipo
    )
    REFERENCES public.reservas (
        solicitud_id,
        id,
        tipo
    ),

    FOREIGN KEY (
        solicitud_id,
        servicio_id,
        tipo
    )
    REFERENCES public.servicios (
        solicitud_id,
        id,
        tipo
    )
);

-- =========================================
-- 4. DOCUMENTOS ADJUNTOS
-- =========================================

CREATE TABLE public.adjuntos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    reserva_id UUID NOT NULL,

    tipo public.tipo_servicio NOT NULL,

    nombre_archivo TEXT NOT NULL,

    ruta_storage TEXT NOT NULL UNIQUE,

    mime_type TEXT NOT NULL
        DEFAULT 'application/pdf',

    tamano_bytes BIGINT NOT NULL,

    subido_por UUID NOT NULL
        REFERENCES public.profiles(id),

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    FOREIGN KEY (
        reserva_id,
        tipo
    )
    REFERENCES public.reservas (
        id,
        tipo
    ),

    CHECK (tipo IN ('vuelo', 'hotel')),

    CHECK (mime_type = 'application/pdf'),

    CHECK (
        tamano_bytes > 0
        AND tamano_bytes <= 20971520
    ),

    CHECK (length(trim(nombre_archivo)) > 0),

    CHECK (length(trim(ruta_storage)) > 0)
);

-- =========================================
-- 5. MOVIMIENTOS FINANCIEROS
-- =========================================

CREATE TABLE public.movimientos_costos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    reserva_id UUID NOT NULL,

    tipo_servicio public.tipo_servicio NOT NULL,

    tipo_movimiento public.tipo_movimiento_costo
        NOT NULL,

    valor_cop NUMERIC(16,2) NOT NULL,

    fecha_movimiento DATE NOT NULL
        DEFAULT (
            timezone(
                'America/Bogota',
                now()
            )::date
        ),

    concepto TEXT,

    referencia_pago TEXT,

    movimiento_origen_id UUID,

    registrado_por UUID NOT NULL
        REFERENCES public.profiles(id),

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (reserva_id, id),

    FOREIGN KEY (
        reserva_id,
        tipo_servicio
    )
    REFERENCES public.reservas (
        id,
        tipo
    ),

    FOREIGN KEY (
        reserva_id,
        movimiento_origen_id
    )
    REFERENCES public.movimientos_costos (
        reserva_id,
        id
    ),

    -- No se registran costos de traslados.

    CHECK (
        tipo_servicio IN ('vuelo', 'hotel')
    ),

    -- Convencion de signos financieros.

    CHECK (
        (
            tipo_movimiento = 'compra'
            AND valor_cop >= 0
        )
        OR (
            tipo_movimiento = 'penalidad'
            AND valor_cop > 0
        )
        OR (
            tipo_movimiento = 'devolucion'
            AND valor_cop < 0
        )
        OR (
            tipo_movimiento = 'ajuste'
            AND valor_cop <> 0
        )
    ),

    -- Las correcciones deben justificarse.

    CHECK (
        tipo_movimiento = 'compra'
        OR NULLIF(trim(concepto), '') IS NOT NULL
    ),

    CHECK (
        movimiento_origen_id IS NULL
        OR movimiento_origen_id <> id
    )
);

-- =========================================
-- 6. INDICES
-- =========================================

CREATE INDEX reservas_solicitud_idx
ON public.reservas (solicitud_id);

CREATE INDEX reservas_tipo_idx
ON public.reservas (tipo);

CREATE INDEX reservas_fecha_idx
ON public.reservas (fecha_reserva);

CREATE INDEX reserva_servicios_servicio_idx
ON public.reserva_servicios (servicio_id);

CREATE INDEX adjuntos_reserva_idx
ON public.adjuntos (reserva_id);

CREATE INDEX movimientos_reserva_idx
ON public.movimientos_costos (reserva_id);

CREATE INDEX movimientos_fecha_idx
ON public.movimientos_costos (
    fecha_movimiento DESC
);

CREATE INDEX movimientos_tipo_idx
ON public.movimientos_costos (
    tipo_movimiento
);

-- =========================================
-- 7. SEGURIDAD PREVENTIVA
-- =========================================

ALTER TABLE public.reservas
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.reserva_servicios
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.adjuntos
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.movimientos_costos
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    public.reservas,
    public.reserva_servicios,
    public.adjuntos,
    public.movimientos_costos
FROM PUBLIC, anon, authenticated;

COMMIT;