-- Reconciliación de seguridad posterior a las migraciones históricas.
-- Corrige políticas permisivas duplicadas y activa RLS explícitamente.
BEGIN;

ALTER TABLE public.bens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc10 ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc11 ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc04 ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.funcionarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notificaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.estructuras ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dependencias ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ubicaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auditoria ENABLE ROW LEVEL SECURITY;

-- Las políticas antiguas con nombres distintos sobrevivían a 025 y se
-- combinaban con OR. Se eliminan antes de dejar una política canónica.
DROP POLICY IF EXISTS "FC04: lectura por dependencia" ON public.fc04;
DROP POLICY IF EXISTS "FC10: lectura por dependencia" ON public.fc10;
DROP POLICY IF EXISTS "FC04" ON public.fc04;
DROP POLICY IF EXISTS "FC10" ON public.fc10;
DROP POLICY IF EXISTS "Estructuras: cualquiera puede proponer una unidad" ON public.estructuras;
DROP POLICY IF EXISTS "Estructuras: inserción validada" ON public.estructuras;

CREATE POLICY "Estructuras: inserción validada" ON public.estructuras
  FOR INSERT TO authenticated
  WITH CHECK (
    NOT public.es_consultor_inventario_actual()
    AND coalesce(data ->> 'tipoRegistro', '') = 'ESTRUCTURA'
    AND lower(coalesce(data ->> 'tipoEstructura', '')) IN ('unidad', 'reparticion', 'dependencia', 'area')
    AND length(btrim(coalesce(data ->> 'nombre', ''))) BETWEEN 1 AND 200
    AND length(btrim(coalesce(data ->> 'codigo', ''))) BETWEEN 1 AND 40
  );

-- La inserción directa de bajas debe tener las mismas garantías que la RPC.
DROP POLICY IF EXISTS "Notificaciones: alta propia o privilegiada" ON public.notificaciones;
CREATE POLICY "Notificaciones: alta propia o privilegiada" ON public.notificaciones
  FOR INSERT TO authenticated
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', '')) = lower(coalesce(public.dependencia_actual(), ''))
      AND lower(coalesce(data ->> 'solicitante', '')) = lower(coalesce(public.usuario_actual(), ''))
      AND (
        coalesce(data ->> 'tipo', '') NOT IN ('BAJA_BIEN', 'BAJA_FUNCIONARIO')
        OR (
          coalesce(data ->> 'estado', 'PENDIENTE') = 'PENDIENTE'
          AND (
            (data ->> 'tipo' = 'BAJA_BIEN' AND EXISTS (
              SELECT 1 FROM public.bens b
              WHERE b.id = coalesce(data ->> 'bienId', data ->> 'bien_id')
                AND lower(coalesce(b.data ->> 'dependencia', '')) = lower(coalesce(public.dependencia_actual(), ''))
            ))
            OR (data ->> 'tipo' = 'BAJA_FUNCIONARIO' AND EXISTS (
              SELECT 1 FROM public.funcionarios f
              WHERE f.id::text = coalesce(data ->> 'funcionarioId', data ->> 'funcionario_id')
                AND lower(coalesce(f.dependencia, '')) = lower(coalesce(public.dependencia_actual(), ''))
            ))
          )
        )
      )
    )
  );

CREATE OR REPLACE FUNCTION public.total_inventario_dependencia(p_dependencia TEXT)
RETURNS BIGINT LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp AS $$
  SELECT COALESCE((
    SELECT r.total FROM public.resumen_inventario_dependencia r
    WHERE lower(r.dependencia) = lower(btrim(p_dependencia))
  ), 0)::bigint;
$$;

REVOKE ALL ON FUNCTION public.total_inventario_dependencia(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.total_inventario_dependencia(TEXT) TO authenticated;

DO $$
BEGIN
  IF to_regclass('public.schema_migrations') IS NOT NULL THEN
    INSERT INTO public.schema_migrations (nombre)
    VALUES ('036_reconciliacion_seguridad_y_politicas.sql')
    ON CONFLICT (nombre) DO NOTHING;
  END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
