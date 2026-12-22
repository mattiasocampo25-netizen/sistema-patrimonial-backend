-- Alinea la autorización del trigger con los roles normalizados por la UI.
-- Permite editar campos patrimoniales a perfiles administrativos aunque el
-- cargo esté almacenado como "Administrador" (o con mayúsculas/espacios).
BEGIN;

CREATE OR REPLACE FUNCTION public.es_privilegiado_actual() RETURNS boolean
  LANGUAGE sql STABLE SECURITY DEFINER
  SET search_path = public, pg_temp
AS $$
  SELECT lower(btrim(coalesce(public.cargo_actual(), ''))) IN (
    'admin', 'administrator', 'administracion', 'administrador',
    'administrador general', 'administrador del sistema',
    'desarrollador', 'dev'
  );
$$;

DO $$
BEGIN
  IF to_regclass('public.schema_migrations') IS NOT NULL THEN
    INSERT INTO public.schema_migrations (nombre)
    VALUES ('034_normalizar_privilegio_edicion_bienes.sql')
    ON CONFLICT (nombre) DO NOTHING;
  END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
