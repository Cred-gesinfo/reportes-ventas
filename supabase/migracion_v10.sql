BEGIN;
CREATE TABLE IF NOT EXISTS public.catalogo_productos_web (
 codigo text PRIMARY KEY, proveedor text, generico text, propiedades jsonb NOT NULL,
 actualizado timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS catalogo_productos_proveedor_idx ON public.catalogo_productos_web(proveedor);
CREATE INDEX IF NOT EXISTS catalogo_productos_generico_idx ON public.catalogo_productos_web(generico);
ALTER TABLE public.catalogo_productos_web ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.catalogo_productos_web FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.catalogo_productos_web TO service_role;
COMMIT;
NOTIFY pgrst, 'reload schema';
