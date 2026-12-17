-- =============================================================================
-- PAUTAS DE EMBARCACIÓN SEGURIDAD Y HABITABILIDAD  ·  2026-12-08
-- Carga las dos "Lista de chequeo" del Excel del tío (Chequeo de embarcaciones AC nuevo formato.xlsx) como
-- formatos de INSPECCION_EMBARCACION, con criticidad fija y peso por criticidad (Tolerable 1, Moderado 2,
-- Importante 3, Intolerable 4). Ver docs/planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md.
-- - Agrega 'Importante' al enum nivel_criticidad (formulario_items, inspeccion_respuestas).
-- - Amplía actividades_formato_informe_check con SEGURIDAD y HABITABILIDAD.
-- - Inserta las preguntas (tipo_actividad INSPECCION_EMBARCACION_SEGURIDAD / _HABITABILIDAD = banco de preguntas;
--   la actividad sigue siendo INSPECCION_EMBARCACION con formato_informe = SEGURIDAD / HABITABILIDAD).
-- Texto: solo se corrigió ortografía y "Adm" -> "Administrativo"; el contenido es el del Excel.
-- Ejecutar MANUALMENTE. Reejecutable: sí (IF NOT EXISTS, check recreado, insert solo si el banco está vacío).
-- Pasos: 0 (solo lectura) -> 1a (enum, fuera de transacción) -> 1b (BEGIN..COMMIT) -> 2 (verificar).
-- =============================================================================

-- 0. SOLO LECTURA
-- Esperado: sin 'Importante'.
select string_agg(e.enumlabel, ',' order by e.enumsortorder)
from pg_type t join pg_enum e on e.enumtypid = t.oid where t.typname = 'nivel_criticidad';
-- Esperado: 0 filas.
select tipo_actividad, count(*) from public.formulario_items where tipo_actividad in ('INSPECCION_EMBARCACION_SEGURIDAD', 'INSPECCION_EMBARCACION_HABITABILIDAD') group by 1;

-- 1a. ENUM (un valor nuevo de enum no se puede usar en la misma transacción en que se agrega)
ALTER TYPE public.nivel_criticidad ADD VALUE IF NOT EXISTS 'Importante' AFTER 'Moderado';

-- 1b. CAMBIO
BEGIN;

ALTER TABLE public.actividades DROP CONSTRAINT IF EXISTS actividades_formato_informe_check;
ALTER TABLE public.actividades ADD CONSTRAINT actividades_formato_informe_check CHECK (
  formato_informe IS NULL
  OR formato_informe = ANY (ARRAY['ESTANDAR', 'SEAROV', 'SEGURIDAD', 'HABITABILIDAD'])
);

-- Lista de chequeo de Seguridad: 34 preguntas.
INSERT INTO public.formulario_items
  (tipo_actividad, categoria, pregunta, criticidad, orden, activo, peso)
SELECT v.* FROM (VALUES
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Administrativo', 'Se cuenta con permiso de embarco vigente y asociado al personal a bordo', 'Importante'::public.nivel_criticidad, 1, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Administrativo', 'Se cuenta con bitácora de mantención y/o certificado del brazo hidráulico', 'Moderado'::public.nivel_criticidad, 2, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se cuenta con extintor tipo K u otro tipo en cocina, operativo y con mantención al día', 'Importante'::public.nivel_criticidad, 3, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se cuenta con sensor de humo operativo en cocina', 'Importante'::public.nivel_criticidad, 4, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se visualiza sistema eléctrico en buen estado en cocina', 'Importante'::public.nivel_criticidad, 5, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Dispositivos pirotécnicos disponibles, vigentes y conforme a cantidad según plano', 'Importante'::public.nivel_criticidad, 6, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se cuenta con señalización de evacuación y salidas de emergencias en camarotes y área de cocina', 'Tolerable'::public.nivel_criticidad, 7, true, 1::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se cuenta con botiquín con insumos vigentes y en cantidad según embarcación', 'Moderado'::public.nivel_criticidad, 8, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cocina - Comedor', 'Se cuenta con chalecos salvavidas en cantidad y buen estado exclusivos para emergencias', 'Importante'::public.nivel_criticidad, 9, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Puente', 'Sistemas de navegación y comunicación operativos', 'Intolerable'::public.nivel_criticidad, 10, true, 4::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Puente', 'Se cuenta con luces de navegación operativas', 'Importante'::public.nivel_criticidad, 11, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Puente', 'Se cuenta con iluminación para faenas nocturnas operativas', 'Importante'::public.nivel_criticidad, 12, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Puente', 'Sistemas de alarmas operativos y conectados a panel central del puente', 'Importante'::public.nivel_criticidad, 13, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Camarotes', 'Se cuenta con sensor de humo operativo en sector de camarotes', 'Importante'::public.nivel_criticidad, 14, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Camarotes', 'Se visualiza sistema eléctrico en buen estado, sin cableado eléctrico visible en camarotes', 'Importante'::public.nivel_criticidad, 15, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con demarcación de áreas donde existan líneas de fuego', 'Moderado'::public.nivel_criticidad, 16, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con ramal de incendios y/o motobomba auxiliar operativos y en buen estado', 'Importante'::public.nivel_criticidad, 17, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con señalización de peligros en cubierta en cantidad y forma (peligros, obligaciones, prohibiciones, uso de EPP, otros)', 'Moderado'::public.nivel_criticidad, 18, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con sistema anti deslizante en áreas de mayor riesgos de caídas, siendo escaleras y áreas de operación', 'Moderado'::public.nivel_criticidad, 19, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con bote auxiliar en buen estado y operativo', 'Moderado'::public.nivel_criticidad, 20, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Cubierta', 'Se cuenta con salvavidas circulares en buen estado y acordes al plano de seguridad', 'Moderado'::public.nivel_criticidad, 21, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con sensor de humo operativo en sector de sala de máquinas', 'Importante'::public.nivel_criticidad, 22, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se visualiza sistema eléctrico en buen estado, sin cableado eléctrico visible en sala de máquinas', 'Importante'::public.nivel_criticidad, 23, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con señalización de evacuación y salidas de emergencias en sala de máquinas', 'Importante'::public.nivel_criticidad, 24, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con señalización de peligros en sala de máquinas, en cantidad y forma (peligros, obligaciones, prohibiciones, uso de EPP, otros)', 'Moderado'::public.nivel_criticidad, 25, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con las áreas calientes protegidas en su totalidad', 'Importante'::public.nivel_criticidad, 26, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con las partes móviles expuestas protegidas en su totalidad', 'Intolerable'::public.nivel_criticidad, 27, true, 4::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se cuenta con sensores de humo operativos en sala de máquinas', 'Importante'::public.nivel_criticidad, 28, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Sistema de achique se encuentra operativo', 'Intolerable'::public.nivel_criticidad, 29, true, 4::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Se visualizan movimientos del eje durante faenas de buceo', 'Importante'::public.nivel_criticidad, 30, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Sala de máquinas', 'Sistema de corte remoto de combustible operativo', 'Importante'::public.nivel_criticidad, 31, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Brazo hidráulico', 'Brazo hidráulico se encuentra empotrado a la estructura', 'Importante'::public.nivel_criticidad, 32, true, 3::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Brazo hidráulico', 'Gancho cuenta con seguro operativo y en buen estado', 'Moderado'::public.nivel_criticidad, 33, true, 2::real),
    ('INSPECCION_EMBARCACION_SEGURIDAD', 'Brazo hidráulico', 'Se observan mangueras del brazo hidráulico sin fugas', 'Importante'::public.nivel_criticidad, 34, true, 3::real)
) AS v(tipo_actividad, categoria, pregunta, criticidad, orden, activo, peso)
WHERE NOT EXISTS (
  SELECT 1 FROM public.formulario_items WHERE tipo_actividad = 'INSPECCION_EMBARCACION_SEGURIDAD'
);

-- Lista de chequeo Habitabilidad: 24 preguntas.
INSERT INTO public.formulario_items
  (tipo_actividad, categoria, pregunta, criticidad, orden, activo, peso)
SELECT v.* FROM (VALUES
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Documentos de trabajadores (Contratos - Registro Rihos - Recepción EPP (no más de 6 meses))', 'Moderado'::public.nivel_criticidad, 1, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Certificado de inspección de balsa salvavidas vigente', 'Importante'::public.nivel_criticidad, 2, true, 3::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Certificado de mantención y recarga de Extintores', 'Importante'::public.nivel_criticidad, 3, true, 3::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con procedimientos de trabajo en terreno específicos de las labores a ejecutar', 'Moderado'::public.nivel_criticidad, 4, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con los registros de capacitación de los procedimientos de trabajo seguro', 'Tolerable'::public.nivel_criticidad, 5, true, 1::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con Registros AST, al menos formato a disposición', 'Moderado'::public.nivel_criticidad, 6, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con permiso de embarco vigente y asociado al personal a bordo', 'Importante'::public.nivel_criticidad, 7, true, 3::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con plano de seguridad de la embarcación', 'Moderado'::public.nivel_criticidad, 8, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Se cuenta con personal rigger capacitado y con sus registros', 'Moderado'::public.nivel_criticidad, 9, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Administrativo', 'Todo el personal cuenta con sus implementos de protección personal en buen estado y según temporada', 'Moderado'::public.nivel_criticidad, 10, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se cuenta con agua potable en cantidad y estado conforme', 'Importante'::public.nivel_criticidad, 11, true, 3::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Cocina cuenta con sistema antivuelco', 'Importante'::public.nivel_criticidad, 12, true, 3::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se encuentra área de almacenamiento de no perecibles en buen estado', 'Moderado'::public.nivel_criticidad, 13, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se encuentra área de almacenamiento de perecibles en buen estado', 'Moderado'::public.nivel_criticidad, 14, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se cuenta con almacenamiento adecuado de insumos y útiles de aseo', 'Tolerable'::public.nivel_criticidad, 15, true, 1::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se visualiza orden y aseo en general en cocina y sector de comedor', 'Tolerable'::public.nivel_criticidad, 16, true, 1::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se encuentra balón de gas atrincado y con llave de corte operativa', 'Moderado'::public.nivel_criticidad, 17, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Cocina - Comedor', 'Se cuenta con sistema de ventilación natural o forzado en cocina', 'Moderado'::public.nivel_criticidad, 18, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Servicios higiénicos', 'WC y duchas en buenas condiciones de orden y aseo y operativas', 'Tolerable'::public.nivel_criticidad, 19, true, 1::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Servicios higiénicos', 'Se cuenta con agua fría y caliente a disposición y operativa', 'Moderado'::public.nivel_criticidad, 20, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Camarotes', 'Se encuentran colchones y almohadas en buen estado, sin presencia de hongos o humedad', 'Moderado'::public.nivel_criticidad, 21, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Camarotes', 'Se cuenta con sistema de calefacción operativo y en buen estado', 'Moderado'::public.nivel_criticidad, 22, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Camarotes', 'Medición de calidad del aire óptimo', 'Moderado'::public.nivel_criticidad, 23, true, 2::real),
    ('INSPECCION_EMBARCACION_HABITABILIDAD', 'Camarotes', 'Se cuenta con sistema de ventilación natural o forzado en camarotes', 'Moderado'::public.nivel_criticidad, 24, true, 2::real)
) AS v(tipo_actividad, categoria, pregunta, criticidad, orden, activo, peso)
WHERE NOT EXISTS (
  SELECT 1 FROM public.formulario_items WHERE tipo_actividad = 'INSPECCION_EMBARCACION_HABITABILIDAD'
);

COMMIT;

-- 2. SOLO LECTURA
-- Esperado: HABITABILIDAD 24 (peso 49), SEGURIDAD 34 (peso 94).
select tipo_actividad, count(*), sum(peso) from public.formulario_items
where tipo_actividad in ('INSPECCION_EMBARCACION_SEGURIDAD', 'INSPECCION_EMBARCACION_HABITABILIDAD') and activo group by 1 order by 1;
select tipo_actividad, criticidad::text, count(*) from public.formulario_items
where tipo_actividad in ('INSPECCION_EMBARCACION_SEGURIDAD', 'INSPECCION_EMBARCACION_HABITABILIDAD') group by 1, 2 order by 1, 2;
