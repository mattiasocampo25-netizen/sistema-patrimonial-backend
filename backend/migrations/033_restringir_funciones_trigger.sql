-- Las funciones de trigger no son endpoints públicos ni deben ser invocables
-- por roles de la API. El trigger continúa ejecutándolas dentro de PostgreSQL.
REVOKE EXECUTE ON FUNCTION public.proteger_campos_bien() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.auditar_eliminacion_documento() FROM PUBLIC, anon, authenticated;
