-- Optimización segura de las consultas más costosas del panel.
-- No elimina índices ni modifica políticas existentes.
-- Aplicar como postgres en Supabase SQL Editor.
BEGIN;

-- Las consultas de la aplicación comparan la dependencia en minúsculas.
-- El índice anterior sobre data->>'dependencia' no podía aprovecharse
-- completamente por la función lower().
CREATE INDEX IF NOT EXISTS idx_bens_dependencia_lower
  ON public.bens ((lower(btrim(data ->> 'dependencia'))));

CREATE INDEX IF NOT EXISTS idx_auditoria_dependencia_fecha_desc
  ON public.auditoria (dependencia, fecha DESC);

-- Evita recalcular el contexto de seguridad una vez por cada bien leído.
-- Las funciones son STABLE; el contexto se obtiene una sola vez por llamada.
CREATE OR REPLACE FUNCTION public.resumen_por_dependencia()
RETURNS TABLE (dependencia text, total bigint, buenos bigint, valor numeric)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH contexto AS (
    SELECT
      public.es_privilegiado_actual() AS privilegiado,
      lower(coalesce(public.dependencia_actual(), '')) AS dependencia_actual
  ), visibles AS (
    SELECT
      b.data ->> 'dependencia' AS dep,
      b.data ->> 'estadoConservacion' AS estado,
      COALESCE(
        NULLIF(regexp_replace(coalesce(b.data ->> 'valorUnitario', ''), '[^0-9]', '', 'g'), '')::numeric,
        0
      ) AS valor
    FROM public.bens b
    CROSS JOIN contexto c
    WHERE c.privilegiado
      OR lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = c.dependencia_actual
  )
  SELECT v.dep, count(*)::bigint,
    count(*) FILTER (WHERE v.estado IN ('Bueno', 'Muy bueno'))::bigint,
    coalesce(sum(v.valor), 0)::numeric
  FROM visibles v
  WHERE v.dep IS NOT NULL AND btrim(v.dep) <> ''
  GROUP BY v.dep
  ORDER BY count(*) DESC, v.dep;
$$;

CREATE OR REPLACE FUNCTION public.resumen_asignaciones_por_dependencia()
RETURNS TABLE (dependencia text, total bigint, asignados bigint)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH contexto AS (
    SELECT
      public.es_privilegiado_actual() AS privilegiado,
      lower(coalesce(public.dependencia_actual(), '')) AS dependencia_actual
  ), visibles AS (
    SELECT
      b.data ->> 'dependencia' AS dep,
      upper(btrim(coalesce(b.data ->> 'funcionario', ''))) AS responsable
    FROM public.bens b
    CROSS JOIN contexto c
    WHERE upper(btrim(coalesce(b.data ->> 'estadoConservacion', ''))) <> 'DE BAJA'
      AND (c.privilegiado
        OR lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = c.dependencia_actual)
  )
  SELECT v.dep, count(*)::bigint,
    count(*) FILTER (WHERE v.responsable <> '' AND v.responsable NOT IN (
      '-', '—', 'S/A', 'S/C', 'N/A', 'NA', 'PENDIENTE', 'POR ASIGNAR',
      'SIN ASIGNAR', 'SIN ASIGNACION', 'SIN RESPONSABLE', 'SIN FUNCIONARIO',
      'NO ASIGNADO', 'NO ASIGNADA', 'LIBRE PARA ASIGNAR',
      'LIBRES PARA ASIGNAR', 'DISPONIBLE PARA ASIGNAR'
    ))::bigint
  FROM visibles v
  WHERE v.dep IS NOT NULL AND btrim(v.dep) <> ''
  GROUP BY v.dep
  ORDER BY count(*) DESC, v.dep;
$$;

REVOKE ALL ON FUNCTION public.resumen_por_dependencia() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resumen_por_dependencia() TO authenticated;
REVOKE ALL ON FUNCTION public.resumen_asignaciones_por_dependencia() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resumen_asignaciones_por_dependencia() TO authenticated;

COMMIT;
