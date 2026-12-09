-- Resumen precalculado para evitar escanear public.bens en cada apertura del panel.
-- Mantiene el mismo resultado y el mismo alcance por dependencia.
BEGIN;

CREATE TABLE IF NOT EXISTS public.resumen_inventario_dependencia (
  dependencia TEXT PRIMARY KEY,
  total BIGINT NOT NULL DEFAULT 0,
  buenos BIGINT NOT NULL DEFAULT 0,
  valor NUMERIC NOT NULL DEFAULT 0,
  activos BIGINT NOT NULL DEFAULT 0,
  asignados BIGINT NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.resumen_inventario_dependencia ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.resumen_inventario_dependencia FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.actualizar_resumen_inventario_dependencia(p_dependencia TEXT)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF p_dependencia IS NULL OR btrim(p_dependencia) = '' THEN
    RETURN;
  END IF;

  INSERT INTO public.resumen_inventario_dependencia
    (dependencia, total, buenos, valor, activos, asignados, updated_at)
  SELECT
    btrim(b.data ->> 'dependencia'),
    count(*)::bigint,
    count(*) FILTER (WHERE b.data ->> 'estadoConservacion' IN ('Bueno', 'Muy bueno'))::bigint,
    coalesce(sum(coalesce(nullif(regexp_replace(coalesce(b.data ->> 'valorUnitario', ''), '[^0-9]', '', 'g'), '')::numeric, 0)), 0)::numeric,
    count(*) FILTER (WHERE upper(btrim(coalesce(b.data ->> 'estadoConservacion', ''))) <> 'DE BAJA')::bigint,
    count(*) FILTER (WHERE upper(btrim(coalesce(b.data ->> 'estadoConservacion', ''))) <> 'DE BAJA'
      AND upper(btrim(coalesce(b.data ->> 'funcionario', ''))) <> ''
      AND upper(btrim(coalesce(b.data ->> 'funcionario', ''))) NOT IN (
        '-', '—', 'S/A', 'S/C', 'N/A', 'NA', 'PENDIENTE', 'POR ASIGNAR',
        'SIN ASIGNAR', 'SIN ASIGNACION', 'SIN RESPONSABLE', 'SIN FUNCIONARIO',
        'NO ASIGNADO', 'NO ASIGNADA', 'LIBRE PARA ASIGNAR',
        'LIBRES PARA ASIGNAR', 'DISPONIBLE PARA ASIGNAR'
      ))::bigint,
    now()
  FROM public.bens b
  WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(p_dependencia))
  GROUP BY btrim(b.data ->> 'dependencia')
  ON CONFLICT (dependencia) DO UPDATE SET
    total = EXCLUDED.total,
    buenos = EXCLUDED.buenos,
    valor = EXCLUDED.valor,
    activos = EXCLUDED.activos,
    asignados = EXCLUDED.asignados,
    updated_at = now();

  IF NOT FOUND THEN
    DELETE FROM public.resumen_inventario_dependencia
    WHERE lower(dependencia) = lower(btrim(p_dependencia));
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.actualizar_resumen_inventario_dependencia(TEXT) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.sincronizar_resumen_inventario_dependencia()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF TG_OP IN ('DELETE', 'UPDATE') THEN
    PERFORM public.actualizar_resumen_inventario_dependencia(OLD.data ->> 'dependencia');
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') THEN
    PERFORM public.actualizar_resumen_inventario_dependencia(NEW.data ->> 'dependencia');
  END IF;
  RETURN coalesce(NEW, OLD);
END;
$$;

REVOKE ALL ON FUNCTION public.sincronizar_resumen_inventario_dependencia() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_sincronizar_resumen_inventario ON public.bens;
CREATE TRIGGER trg_sincronizar_resumen_inventario
AFTER INSERT OR UPDATE OF data OR DELETE ON public.bens
FOR EACH ROW EXECUTE FUNCTION public.sincronizar_resumen_inventario_dependencia();

-- Carga inicial. Se ejecuta una sola vez durante la migración.
DO $$
DECLARE r RECORD;
BEGIN
  FOR r IN
    SELECT DISTINCT btrim(data ->> 'dependencia') AS dependencia
    FROM public.bens
    WHERE data ->> 'dependencia' IS NOT NULL AND btrim(data ->> 'dependencia') <> ''
  LOOP
    PERFORM public.actualizar_resumen_inventario_dependencia(r.dependencia);
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.resumen_por_dependencia()
RETURNS TABLE (dependencia text, total bigint, buenos bigint, valor numeric)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT r.dependencia, r.total, r.buenos, r.valor
  FROM public.resumen_inventario_dependencia r
  WHERE public.es_privilegiado_actual()
     OR lower(r.dependencia) = lower(coalesce(public.dependencia_actual(), ''))
  ORDER BY r.total DESC, r.dependencia;
$$;

CREATE OR REPLACE FUNCTION public.resumen_asignaciones_por_dependencia()
RETURNS TABLE (dependencia text, total bigint, asignados bigint)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT r.dependencia, r.activos, r.asignados
  FROM public.resumen_inventario_dependencia r
  WHERE public.es_privilegiado_actual()
     OR lower(r.dependencia) = lower(coalesce(public.dependencia_actual(), ''))
  ORDER BY r.activos DESC, r.dependencia;
$$;

REVOKE ALL ON FUNCTION public.resumen_por_dependencia() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resumen_por_dependencia() TO authenticated;
REVOKE ALL ON FUNCTION public.resumen_asignaciones_por_dependencia() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resumen_asignaciones_por_dependencia() TO authenticated;

COMMIT;
