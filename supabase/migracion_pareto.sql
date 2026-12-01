BEGIN;
ALTER TABLE public.usuarios DROP CONSTRAINT IF EXISTS usuarios_rol_check;
ALTER TABLE public.usuarios ADD CONSTRAINT usuarios_rol_check CHECK (rol IN ('dueno','gerente','regional','comercial'));
ALTER TABLE public.permisos_pestanas DROP CONSTRAINT IF EXISTS permisos_pestanas_rol_check;
ALTER TABLE public.permisos_pestanas ADD CONSTRAINT permisos_pestanas_rol_check CHECK (rol IN ('gerente','regional','comercial'));
INSERT INTO public.permisos_pestanas VALUES ('comercial','inicio',true),('comercial','pareto',true),('regional','pareto',false),('gerente','pareto',false) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS public.pareto_cortes (fecha date PRIMARY KEY, actualizado timestamptz NOT NULL DEFAULT now(), datos jsonb NOT NULL CHECK(jsonb_typeof(datos)='array'));
ALTER TABLE public.pareto_cortes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.pareto_cortes FROM PUBLIC,anon,authenticated;
GRANT ALL ON public.pareto_cortes TO service_role;
CREATE OR REPLACE FUNCTION public.guardar_acceso_web(p_email text,p_nombre text,p_rol text,p_tiendas text[]) RETURNS void LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
 IF p_rol NOT IN ('gerente','regional','comercial') OR lower(p_email)='rescobedo@crediland.com.mx' THEN RAISE EXCEPTION 'Rol o usuario no permitido'; END IF;
 IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)=lower(p_email)) THEN RAISE EXCEPTION 'Usuario no registrado en Auth'; END IF;
 IF EXISTS (SELECT 1 FROM public.usuarios WHERE lower(email)=lower(p_email) AND rol='dueno') THEN RAISE EXCEPTION 'Administrador protegido'; END IF;
 INSERT INTO public.usuarios(email,nombre,rol) VALUES(lower(p_email),p_nombre,p_rol) ON CONFLICT(email) DO UPDATE SET nombre=excluded.nombre,rol=excluded.rol;
 DELETE FROM public.usuario_tiendas WHERE email=lower(p_email);
 IF p_rol='gerente' THEN INSERT INTO public.usuario_tiendas(email,clave_muebleria) SELECT lower(p_email),clave FROM public.tiendas WHERE clave=ANY(p_tiendas); END IF;
END; $$;
REVOKE ALL ON FUNCTION public.guardar_acceso_web(text,text,text,text[]) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.guardar_acceso_web(text,text,text,text[]) TO service_role;

COMMIT;
NOTIFY pgrst, 'reload schema';
