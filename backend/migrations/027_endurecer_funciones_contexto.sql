-- Endurece el ACL de funciones SECURITY DEFINER usadas por las políticas RLS.
-- No cambia el modelo de autorización: solo evita ejecución por roles públicos.
BEGIN;

REVOKE ALL ON FUNCTION public.cargo_actual() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cargo_actual() TO authenticated;

REVOKE ALL ON FUNCTION public.dependencia_actual() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dependencia_actual() TO authenticated;

REVOKE ALL ON FUNCTION public.es_privilegiado_actual() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.es_privilegiado_actual() TO authenticated;

REVOKE ALL ON FUNCTION public.usuario_actual() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.usuario_actual() TO authenticated;

-- La autenticación vigente usa Supabase Auth directamente. Se conserva la RPC
-- por compatibilidad histórica, pero se deja con search_path seguro y sin
-- ejecución pública para evitar regresiones futuras.
CREATE OR REPLACE FUNCTION public.verificar_login(p_username text, p_password text)
RETURNS TABLE(username text, nombre text, cargo text, dependencia text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN QUERY
  SELECT u.username, u.nombre, u.cargo, u.dependencia
  FROM public.usuarios AS u
  WHERE lower(btrim(u.username)) = lower(btrim(p_username))
    AND u.password = crypt(p_password, u.password);
END;
$$;

REVOKE ALL ON FUNCTION public.verificar_login(text, text) FROM PUBLIC, anon;

DO $$
BEGIN
  IF to_regclass('public.schema_migrations') IS NOT NULL THEN
    INSERT INTO public.schema_migrations (nombre)
    VALUES ('027_endurecer_funciones_contexto.sql')
    ON CONFLICT (nombre) DO NOTHING;
  END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
