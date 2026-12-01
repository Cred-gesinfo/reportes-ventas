BEGIN;
ALTER TABLE public.usuarios ADD COLUMN IF NOT EXISTS inicio_min integer NOT NULL DEFAULT 5 CHECK(inicio_min BETWEEN 0 AND 1440);
ALTER TABLE public.usuarios ADD COLUMN IF NOT EXISTS reset_min integer NOT NULL DEFAULT 20 CHECK(reset_min BETWEEN 0 AND 1440);
INSERT INTO public.permisos_pestanas(rol,pestana,permitido) VALUES ('comercial','inventarios',true),('regional','inventarios',false),('gerente','inventarios',false) ON CONFLICT DO NOTHING;
COMMIT;
NOTIFY pgrst, 'reload schema';
