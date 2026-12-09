-- Conteo rápido para validar la caché local sin ejecutar count(*) sobre bens.
BEGIN;

CREATE OR REPLACE FUNCTION public.total_inventario_dependencia(p_dependencia TEXT)
RETURNS BIGINT
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT coalesce(r.total, 0)::bigint
  FROM public.resumen_inventario_dependencia r
  WHERE lower(r.dependencia) = lower(btrim(p_dependencia))
  LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.total_inventario_dependencia(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.total_inventario_dependencia(TEXT) TO authenticated;

COMMIT;
