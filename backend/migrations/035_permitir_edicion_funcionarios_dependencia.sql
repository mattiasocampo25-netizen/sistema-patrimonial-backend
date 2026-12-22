-- La política RLS permite a los funcionarios editar bienes de su dependencia.
-- El trigger 026 estaba contradiciendo esa regla al bloquear los campos
-- patrimoniales para todo usuario no privilegiado.
BEGIN;

CREATE OR REPLACE FUNCTION public.proteger_campos_bien()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  -- La dependencia solo puede cambiarla un perfil privilegiado. La política
  -- RLS ya limita el UPDATE a la dependencia actual del funcionario.
  IF NOT public.es_privilegiado_actual()
     AND lower(coalesce(OLD.data ->> 'dependencia', ''))
         <> lower(coalesce(NEW.data ->> 'dependencia', '')) THEN
    RAISE EXCEPTION 'La dependencia del bien no puede cambiarse desde este rol'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.schema_migrations') IS NOT NULL THEN
    INSERT INTO public.schema_migrations (nombre)
    VALUES ('035_permitir_edicion_funcionarios_dependencia.sql')
    ON CONFLICT (nombre) DO NOTHING;
  END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
