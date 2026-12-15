-- Vincula el correo real de Supabase Auth con el username interno.
-- No guarda contraseñas: solo resuelve la identidad para RLS y el perfil.
BEGIN;

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS auth_email TEXT;

UPDATE public.usuarios SET auth_email = 'mattiasocampo25@gmail.com'
  WHERE lower(username) = 'mocampo';
UPDATE public.usuarios SET auth_email = 'lsanchez@unp.edu.py'
  WHERE lower(username) = 'lsanchez';
UPDATE public.usuarios SET auth_email = 'jsanchez@unp.edu.py'
  WHERE lower(username) = 'jsanchez';
UPDATE public.usuarios SET auth_email = 'dquintana@unp.edu.py'
  WHERE lower(username) = 'dquintana';
UPDATE public.usuarios SET auth_email = 'velazcohector917@gmail.com'
  WHERE lower(username) = 'contables';

CREATE UNIQUE INDEX IF NOT EXISTS usuarios_auth_email_uq
  ON public.usuarios (lower(auth_email))
  WHERE auth_email IS NOT NULL;

CREATE OR REPLACE FUNCTION public.usuario_actual() RETURNS text
  LANGUAGE sql STABLE SECURITY DEFINER
  SET search_path = public, pg_temp
AS $$
  SELECT u.username
  FROM public.usuarios u
  WHERE lower(coalesce(u.auth_email, '')) = lower(coalesce(auth.jwt() ->> 'email', ''))
     OR (u.auth_email IS NULL AND lower(u.username) = lower(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1)))
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.cargo_actual() RETURNS text
  LANGUAGE sql STABLE SECURITY DEFINER
  SET search_path = public, pg_temp
AS $$
  SELECT u.cargo FROM public.usuarios u
  WHERE lower(coalesce(u.auth_email, '')) = lower(coalesce(auth.jwt() ->> 'email', ''))
     OR (u.auth_email IS NULL AND lower(u.username) = lower(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1)))
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.dependencia_actual() RETURNS text
  LANGUAGE sql STABLE SECURITY DEFINER
  SET search_path = public, pg_temp
AS $$
  SELECT u.dependencia FROM public.usuarios u
  WHERE lower(coalesce(u.auth_email, '')) = lower(coalesce(auth.jwt() ->> 'email', ''))
     OR (u.auth_email IS NULL AND lower(u.username) = lower(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1)))
  LIMIT 1;
$$;

GRANT SELECT (username, nombre, cargo, dependencia) ON public.usuarios TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
