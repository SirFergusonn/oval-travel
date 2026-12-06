BEGIN;

-- OVAL TRAVEL
-- 01_schema.sql
-- Bloque 1: maestros y usuarios

CREATE TYPE public.rol_usuario AS ENUM (
    'consultor',
    'gestor',
    'administrador'
);

-- =========================================
-- 1. COLABORADORES
-- =========================================

CREATE TABLE public.empleados (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    nombre TEXT NOT NULL,
    tipo_documento TEXT,
    numero_documento TEXT,
    fecha_nacimiento DATE,
    nacionalidad TEXT,

    correo TEXT NOT NULL UNIQUE,
    celular TEXT,

    programa_frecuente_1 TEXT,
    numero_frecuente_1 TEXT,
    programa_frecuente_2 TEXT,
    numero_frecuente_2 TEXT,

    preferencia_asiento TEXT
        CHECK (
            preferencia_asiento IN (
                'ventana',
                'pasillo',
                'indiferente'
            )
        ),

    aerolinea_preferida TEXT,
    hotel_preferido TEXT,
    preferencias_adicionales TEXT,

    activo BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (length(trim(nombre)) > 0),
    CHECK (correo = lower(trim(correo)))
);

CREATE UNIQUE INDEX empleados_documento_unique
ON public.empleados (
    tipo_documento,
    numero_documento
)
WHERE numero_documento IS NOT NULL
  AND tipo_documento IS NOT NULL;

-- =========================================
-- 2. PERFILES DE USUARIO
-- =========================================

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id) ON DELETE CASCADE,

    empleado_id UUID NOT NULL UNIQUE
        REFERENCES public.empleados(id),

    rol public.rol_usuario NOT NULL
        DEFAULT 'consultor',

    activo BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =========================================
-- 3. DOCUMENTOS DE VIAJE
-- =========================================

CREATE TABLE public.documentos_viaje (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    empleado_id UUID NOT NULL
        REFERENCES public.empleados(id),

    tipo TEXT NOT NULL
        CHECK (tipo IN ('pasaporte', 'visa')),

    numero TEXT NOT NULL,
    pais TEXT NOT NULL,
    tipo_visa TEXT,

    fecha_vencimiento DATE NOT NULL,

    activo BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    UNIQUE (empleado_id, tipo, pais, numero)
);

CREATE INDEX documentos_empleado_idx
ON public.documentos_viaje (empleado_id);

CREATE INDEX documentos_vencimiento_idx
ON public.documentos_viaje (fecha_vencimiento)
WHERE activo = TRUE;

-- =========================================
-- 4. PROYECTOS
-- =========================================

CREATE TABLE public.proyectos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    codigo TEXT NOT NULL UNIQUE,
    nombre TEXT NOT NULL,

    activo BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (length(trim(codigo)) > 0),
    CHECK (codigo = trim(codigo)),
    CHECK (length(trim(nombre)) > 0)
);

-- =========================================
-- SEGURIDAD PREVENTIVA
-- =========================================

ALTER TABLE public.empleados
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.profiles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.documentos_viaje
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.proyectos
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    public.empleados,
    public.profiles,
    public.documentos_viaje,
    public.proyectos
FROM PUBLIC, anon, authenticated;

COMMIT;