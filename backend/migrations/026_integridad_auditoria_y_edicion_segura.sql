-- Endurece mutaciones de bienes y conserva trazabilidad de eliminaciones.
BEGIN;

CREATE OR REPLACE FUNCTION public.proteger_campos_bien()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  protegidos CONSTANT text[] := ARRAY[
    'estadoConservacion', 'funcionario', 'ubicacion', 'valor',
    'fechaAdquisicion', 'rotulo', 'cuenta', 'subcuenta', 'analitico1', 'analitico2'
  ];
  campo text;
BEGIN
  IF public.es_privilegiado_actual() THEN RETURN NEW; END IF;
  FOREACH campo IN ARRAY protegidos LOOP
    IF (OLD.data -> campo) IS DISTINCT FROM (NEW.data -> campo) THEN
      RAISE EXCEPTION 'El campo patrimonial % requiere autorización administrativa', campo
        USING ERRCODE = '42501';
    END IF;
  END LOOP;
  IF lower(coalesce(NEW.data ->> 'dependencia', ''))
     <> lower(coalesce(public.dependencia_actual(), '')) THEN
    RAISE EXCEPTION 'La dependencia del bien no puede cambiarse desde este rol'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_campos_bien ON public.bens;
CREATE TRIGGER trg_proteger_campos_bien
  BEFORE UPDATE ON public.bens
  FOR EACH ROW EXECUTE FUNCTION public.proteger_campos_bien();

CREATE OR REPLACE FUNCTION public.auditar_eliminacion_documento()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  INSERT INTO public.auditoria
    (id, tipoRegistro, titulo, mensaje, leido, fecha, bienId, accion, usuario, dependencia)
  VALUES
    (gen_random_uuid()::text, 'AUDITORIA', 'Documento eliminado',
     format('%s eliminado: %s', TG_TABLE_NAME, OLD.id), 0, now()::text,
     coalesce(OLD.data ->> 'bienId', OLD.data ->> 'idBien'), 'eliminar',
     coalesce(public.usuario_actual(), 'sistema'),
     coalesce(public.dependencia_actual(), ''));
  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_auditar_delete_fc04 ON public.fc04;
DROP TRIGGER IF EXISTS trg_auditar_delete_fc10 ON public.fc10;
DROP TRIGGER IF EXISTS trg_auditar_delete_fc11 ON public.fc11;
CREATE TRIGGER trg_auditar_delete_fc04 AFTER DELETE ON public.fc04 FOR EACH ROW EXECUTE FUNCTION public.auditar_eliminacion_documento();
CREATE TRIGGER trg_auditar_delete_fc10 AFTER DELETE ON public.fc10 FOR EACH ROW EXECUTE FUNCTION public.auditar_eliminacion_documento();
CREATE TRIGGER trg_auditar_delete_fc11 AFTER DELETE ON public.fc11 FOR EACH ROW EXECUTE FUNCTION public.auditar_eliminacion_documento();

DO $$
BEGIN
  IF to_regclass('public.schema_migrations') IS NOT NULL THEN
    INSERT INTO public.schema_migrations (nombre)
    VALUES ('026_integridad_auditoria_y_edicion_segura.sql')
    ON CONFLICT (nombre) DO NOTHING;
  END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
