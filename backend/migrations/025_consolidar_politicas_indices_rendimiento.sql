-- Consolida advertencias del Performance Advisor sin ampliar permisos.
-- Las expresiones de las políticas de INSERT se mantienen con la misma
-- semántica efectiva que tenían al combinarse por OR en PostgreSQL.

BEGIN;

DROP POLICY IF EXISTS "Estructuras: cualquiera puede proponer una unidad" ON public.estructuras;
DROP POLICY IF EXISTS "Estructuras: propuesta validada por autenticados" ON public.estructuras;

DROP POLICY IF EXISTS "Estructuras: inserción validada" ON public.estructuras;
CREATE POLICY "Estructuras: inserción validada" ON public.estructuras
  FOR INSERT TO authenticated
  WITH CHECK (
    NOT es_consultor_inventario_actual()
    OR (
      COALESCE(data ->> 'tipoRegistro', '') = 'ESTRUCTURA'
      AND lower(COALESCE(data ->> 'tipoEstructura', '')) IN ('unidad', 'reparticion', 'dependencia', 'area')
      AND length(btrim(COALESCE(data ->> 'nombre', ''))) BETWEEN 1 AND 200
      AND length(btrim(COALESCE(data ->> 'codigo', ''))) BETWEEN 1 AND 40
    )
  );

DROP POLICY IF EXISTS "FC-04: lectura por dependencia" ON public.fc04;
DROP POLICY IF EXISTS "FC-10: lectura por dependencia" ON public.fc10;

DROP INDEX IF EXISTS public.idx_auditoria_dependencia_fecha_desc;
DROP INDEX IF EXISTS public.idx_notificaciones_usuario;

COMMIT;
