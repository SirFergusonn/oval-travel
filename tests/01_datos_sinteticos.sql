BEGIN;

-- OVAL TRAVEL
-- Datos sinteticos para pruebas QA.
-- No ejecutar en produccion.

-- =========================================
-- 1. COLABORADORES FICTICIOS
-- =========================================

INSERT INTO public.empleados (

    nombre,
    correo,
    nacionalidad,
    preferencia_asiento,
    equipaje_mochila,
    equipaje_10kg,
    equipaje_15kg,
    equipaje_23kg,
    activo

)
VALUES

(
    'Administrador QA',
    'admin@oval-travel.example',
    'Colombiana',
    'pasillo',
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    TRUE
),

(
    'Gestor QA',
    'gestor@oval-travel.example',
    'Colombiana',
    'ventana',
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    TRUE
),

(
    'Consultor QA 01',
    'consultor01@oval-travel.example',
    'Colombiana',
    'ventana',
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    TRUE
),

(
    'Consultor QA 02',
    'consultor02@oval-travel.example',
    'Colombiana',
    'pasillo',
    TRUE,
    FALSE,
    FALSE,
    TRUE,
    TRUE
),

(
    'Consultor QA 03',
    'consultor03@oval-travel.example',
    'Colombiana',
    'indiferente',
    TRUE,
    FALSE,
    TRUE,
    FALSE,
    TRUE
)

ON CONFLICT (correo)
DO NOTHING;

-- =========================================
-- 2. PROYECTOS FICTICIOS
-- =========================================

INSERT INTO public.proyectos (

    codigo,
    nombre,
    activo

)
VALUES

(
    'QA-001',
    'QA - Transformacion operativa',
    TRUE
),

(
    'QA-002',
    'QA - Estrategia corporativa',
    TRUE
),

(
    'QA-003',
    'QA - Implementacion tecnologica',
    TRUE
)

ON CONFLICT (codigo)
DO NOTHING;

COMMIT;