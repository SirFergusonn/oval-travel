BEGIN;

-- OVAL TRAVEL
-- 02_schema_operacion.sql
-- Solicitudes, viajeros e itinerarios

-- =========================================
-- 1. TIPOS DE DATOS
-- =========================================

CREATE TYPE public.estado_solicitud AS ENUM (
    'borrador',
    'pendiente',
    'en_gestion',
    'confirmada',
    'cancelada'
);

CREATE TYPE public.tipo_servicio AS ENUM (
    'vuelo',
    'hotel',
    'traslado'
);

CREATE TYPE public.tipo_itinerario AS ENUM (
    'solo_ida',
    'ida_vuelta',
    'multidestino'
);

-- =========================================
-- 2. SOLICITUDES
-- =========================================

CREATE TABLE public.solicitudes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    consecutivo BIGINT GENERATED ALWAYS
        AS IDENTITY UNIQUE,

    solicitante_id UUID NOT NULL
        REFERENCES public.profiles(id),

    proyecto_id UUID
        REFERENCES public.proyectos(id),

    gestor_id UUID
        REFERENCES public.profiles(id),

    tipo_itinerario public.tipo_itinerario,

    estado public.estado_solicitud
        NOT NULL DEFAULT 'borrador',

    comentarios TEXT,

    duplicada_de UUID
        REFERENCES public.solicitudes(id),

    enviada_at TIMESTAMPTZ,
    gestion_iniciada_at TIMESTAMPTZ,
    confirmada_at TIMESTAMPTZ,
    cancelada_at TIMESTAMPTZ,

    motivo_cancelacion TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    CHECK (
        estado IN ('borrador', 'cancelada')
        OR (
            proyecto_id IS NOT NULL
            AND tipo_itinerario IS NOT NULL
            AND enviada_at IS NOT NULL
        )
    ),

    CHECK (
        estado <> 'cancelada'
        OR (
            cancelada_at IS NOT NULL
            AND motivo_cancelacion IS NOT NULL
        )
    )
);

-- =========================================
-- 3. VIAJEROS POR SOLICITUD
-- =========================================

CREATE TABLE public.solicitud_viajeros (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL
        REFERENCES public.solicitudes(id),

    empleado_id UUID NOT NULL
        REFERENCES public.empleados(id),

    observaciones TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (solicitud_id, empleado_id),
    UNIQUE (solicitud_id, id)
);

-- =========================================
-- 4. SERVICIOS E ITINERARIOS
-- =========================================

CREATE TABLE public.servicios (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL
        REFERENCES public.solicitudes(id),

    tipo public.tipo_servicio NOT NULL,

    orden INTEGER NOT NULL DEFAULT 1
        CHECK (orden > 0),

    -- Ubicaciones

    ciudad_origen TEXT,
    ciudad_destino TEXT,
    pais_origen TEXT,
    pais_destino TEXT,

    aeropuerto_origen TEXT,
    aeropuerto_destino TEXT,

    -- Fechas y horarios locales

    fecha_inicio DATE,
    fecha_fin DATE,

    hora_inicio TIME,
    hora_fin TIME,

    zona_horaria_inicio TEXT,
    zona_horaria_fin TEXT,

    franja_horaria_preferida TEXT,

    -- Vuelos

    aerolinea TEXT,
    numero_vuelo TEXT,

    -- Hoteles

    nombre_hotel TEXT,
    direccion_hotel TEXT,
    tipo_habitacion TEXT,

    cantidad_habitaciones INTEGER
        CHECK (cantidad_habitaciones > 0),

    servicios_hotel TEXT,
    preferencia_hotel TEXT,

    -- Traslados

    sentido_traslado TEXT
        CHECK (
            sentido_traslado IN (
                'hacia_aeropuerto',
                'desde_aeropuerto'
            )
        ),

    direccion_recogida TEXT,
    direccion_destino TEXT,

    tipo_transporte TEXT
        CHECK (
            tipo_transporte IN (
                'uber_taxi',
                'transporte_autorizado'
            )
        ),

    -- Información general

    observaciones TEXT,

    cancelado BOOLEAN
        NOT NULL DEFAULT FALSE,

    cancelado_at TIMESTAMPTZ,
    motivo_cancelacion TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (solicitud_id, id),

    CHECK (
        tipo <> 'hotel'
        OR fecha_fin IS NULL
        OR fecha_inicio IS NULL
        OR fecha_fin > fecha_inicio
    ),

    CHECK (
        NOT cancelado
        OR (
            cancelado_at IS NOT NULL
            AND motivo_cancelacion IS NOT NULL
        )
    )
);

-- =========================================
-- 5. ASIGNACION DE SERVICIOS A VIAJEROS
-- =========================================

CREATE TABLE public.servicio_viajeros (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    solicitud_id UUID NOT NULL,

    servicio_id UUID NOT NULL,

    solicitud_viajero_id UUID NOT NULL,

    -- Equipaje individual

    equipaje_mochila BOOLEAN
        NOT NULL DEFAULT FALSE,

    equipaje_10kg BOOLEAN
        NOT NULL DEFAULT FALSE,

    equipaje_15kg BOOLEAN
        NOT NULL DEFAULT FALSE,

    equipaje_23kg BOOLEAN
        NOT NULL DEFAULT FALSE,

    -- Preferencias individuales

    preferencia_asiento TEXT
        CHECK (
            preferencia_asiento IN (
                'ventana',
                'pasillo',
                'indiferente'
            )
        ),

    asiento_asignado TEXT,

    observaciones TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT now(),

    UNIQUE (
        servicio_id,
        solicitud_viajero_id
    ),

    FOREIGN KEY (
        solicitud_id,
        servicio_id
    )
    REFERENCES public.servicios (
        solicitud_id,
        id
    ),

    FOREIGN KEY (
        solicitud_id,
        solicitud_viajero_id
    )
    REFERENCES public.solicitud_viajeros (
        solicitud_id,
        id
    )
);

-- =========================================
-- 6. INDICES
-- =========================================

CREATE INDEX solicitudes_solicitante_idx
ON public.solicitudes (solicitante_id);

CREATE INDEX solicitudes_proyecto_idx
ON public.solicitudes (proyecto_id);

CREATE INDEX solicitudes_gestor_idx
ON public.solicitudes (gestor_id);

CREATE INDEX solicitudes_estado_idx
ON public.solicitudes (estado);

CREATE INDEX solicitudes_created_idx
ON public.solicitudes (created_at DESC);

CREATE INDEX solicitud_viajeros_empleado_idx
ON public.solicitud_viajeros (empleado_id);

CREATE INDEX servicios_solicitud_idx
ON public.servicios (solicitud_id);

CREATE INDEX servicios_fecha_idx
ON public.servicios (fecha_inicio)
WHERE cancelado = FALSE;

CREATE INDEX servicios_tipo_idx
ON public.servicios (tipo);

CREATE INDEX servicio_viajeros_viajero_idx
ON public.servicio_viajeros (
    solicitud_viajero_id
);

-- =========================================
-- 7. SEGURIDAD PREVENTIVA
-- =========================================

ALTER TABLE public.solicitudes
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.solicitud_viajeros
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.servicios
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.servicio_viajeros
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    public.solicitudes,
    public.solicitud_viajeros,
    public.servicios,
    public.servicio_viajeros
FROM PUBLIC, anon, authenticated;

COMMIT;