BEGIN;
CREATE OR REPLACE FUNCTION rpt_ventas(
    p_a_desde date, p_a_hasta date,
    p_l_desde date, p_l_hasta date,
    p_corte   integer DEFAULT NULL,
    p_tiendas text[]  DEFAULT NULL,
    p_l_fin   date    DEFAULT NULL,
    p_formas  text[]  DEFAULT NULL,
    p_c_desde date    DEFAULT NULL,
    p_c_hasta date    DEFAULT NULL
) RETURNS jsonb
LANGUAGE sql STABLE
AS $$
WITH base AS (
    SELECT
        d.fecha,
        d.hr,
        d.clave_muebleria AS tienda,
        d.clave_vendedor  AS vend,
        COALESCE(f.forma_pago, 'Otro') AS forma,
        COALESCE(cg.grupo, g.categoria, 'SIN CATEGORIA') AS cat,
        d.venta_total,
        d.cantidad,
        CASE WHEN NOT d.es_baja THEN d.folio_venta END AS folio,
        CASE WHEN NOT d.es_baja AND COALESCE(trim(d.cuenta), '') <> '' THEN trim(d.cuenta) END AS cuenta,
        CASE
            WHEN d.fecha BETWEEN p_a_desde AND p_a_hasta
                 AND (p_corte IS NULL OR d.fecha < p_a_hasta OR d.hr < p_corte) THEN 'a'
            WHEN d.fecha BETWEEN p_l_desde AND p_l_hasta
                 AND (p_corte IS NULL OR d.fecha < p_l_hasta OR d.hr < p_corte) THEN 'l'
        END AS per,
        (d.fecha BETWEEN COALESCE(p_c_desde, p_l_desde) AND COALESCE(p_c_hasta, p_l_fin, p_l_hasta)) AS lfull   -- periodo de la CUOTA (por defecto el del anio pasado completo)
    FROM ventas_detalle d
    LEFT JOIN formas_pago f       ON f.tipo_venta = d.tipo_venta
    LEFT JOIN tiendas ti          ON ti.clave = d.clave_muebleria
    LEFT JOIN genericos g         ON g.generico = d.generico
    LEFT JOIN categoria_grupos cg ON upper(cg.categoria) = upper(g.categoria)
    WHERE (d.fecha BETWEEN p_a_desde AND p_a_hasta
           OR d.fecha BETWEEN p_l_desde AND COALESCE(p_l_fin, p_l_hasta)
           OR d.fecha BETWEEN COALESCE(p_c_desde, p_l_desde) AND COALESCE(p_c_hasta, p_l_fin, p_l_hasta))
      AND COALESCE(ti.activa, true)
      AND (p_tiendas IS NULL OR d.clave_muebleria = ANY (p_tiendas))
), bf AS (                       -- con el filtro de forma de pago aplicado
    SELECT * FROM base WHERE p_formas IS NULL OR forma = ANY (p_formas)
), x AS (                        -- solo filas que entran al comparativo (con corte de hora)
    SELECT * FROM bf WHERE per IS NOT NULL
)
SELECT jsonb_build_object(
    'total', (
        SELECT jsonb_build_object(
            'a',  COALESCE(sum(venta_total) FILTER (WHERE per = 'a'), 0),
            'l',  COALESCE(sum(venta_total) FILTER (WHERE per = 'l'), 0),
            'ua', COALESCE(sum(cantidad)    FILTER (WHERE per = 'a'), 0),
            'ul', COALESCE(sum(cantidad)    FILTER (WHERE per = 'l'), 0),
            'ta', count(DISTINCT folio)     FILTER (WHERE per = 'a'),
            'tl', count(DISTINCT folio)     FILTER (WHERE per = 'l'),
            'ca', count(DISTINCT cuenta)    FILTER (WHERE per = 'a'),
            'cl', count(DISTINCT cuenta)    FILTER (WHERE per = 'l'))
        FROM x),
    'cuota', (SELECT COALESCE(sum(venta_total), 0) FROM bf WHERE lfull),
    'tiendas', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.a DESC, r.l DESC), '[]'::jsonb) FROM (
            SELECT x.tienda AS clave, COALESCE(t.nombre, x.tienda) AS nombre,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a'), 0) AS a,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'l'), 0) AS l,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'a'), 0) AS ua,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'l'), 0) AS ul,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'a') AS ta,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'l') AS tl
            FROM x LEFT JOIN tiendas t ON t.clave = x.tienda
            GROUP BY x.tienda, t.nombre) r),
    'formas', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.a DESC, r.l DESC), '[]'::jsonb) FROM (
            SELECT b.forma AS nombre,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.per = 'a'), 0) AS a,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.per = 'l'), 0) AS l,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.lfull), 0)     AS c,
                   COALESCE(sum(b.cantidad)    FILTER (WHERE b.per = 'a'), 0) AS ua,
                   COALESCE(sum(b.cantidad)    FILTER (WHERE b.per = 'l'), 0) AS ul
            FROM base b GROUP BY b.forma) r),
    'categorias', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.a DESC, r.l DESC), '[]'::jsonb) FROM (
            SELECT x.cat AS nombre,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a'), 0) AS a,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'l'), 0) AS l,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'a'), 0) AS ua,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'l'), 0) AS ul
            FROM x GROUP BY x.cat) r),
    'vendedores', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.a DESC, r.l DESC), '[]'::jsonb) FROM (
            SELECT COALESCE(x.vend, '') AS clave,
                   COALESCE(v.nombre, CASE WHEN x.vend IS NULL THEN 'SIN VENDEDOR' ELSE 'Vendedor ' || x.vend END) AS nombre,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a'), 0) AS a,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'l'), 0) AS l,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'a'), 0) AS ua,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'l'), 0) AS ul,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'a') AS ta
            FROM x LEFT JOIN vendedores v ON v.clave_vendedor = x.vend
            GROUP BY x.vend, v.nombre) r),
    -- Venta por hora: comparativo seleccionado, con histórico completo para las horas pendientes.
    'horas', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.hr), '[]'::jsonb) FROM (
            SELECT b.hr,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.per = 'a'), 0) AS a,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.fecha BETWEEN p_l_desde AND p_l_hasta), 0) AS l
            FROM bf b WHERE b.hr IS NOT NULL
              AND (b.per = 'a' OR b.fecha BETWEEN p_l_desde AND p_l_hasta)
            GROUP BY b.hr) r),
    -- Venta por MES (pestana Anio). a = este anio hasta la fecha; l = el mes COMPLETO del anio pasado;
    -- lc = el anio pasado a la MISMA fecha (meses anteriores completos y el mes en curso hasta el mismo dia).
    'meses', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.m), '[]'::jsonb) FROM (
            SELECT EXTRACT(month FROM b.fecha)::int AS m,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.per = 'a'), 0) AS a,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.lfull), 0)     AS l,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.per = 'l'), 0) AS lc
            FROM bf b GROUP BY 1) r),
    -- Venta por dia del mes, a dias iguales (anio pasado COMPLETO, sin corte de hora)
    'dias', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.d), '[]'::jsonb) FROM (
            SELECT EXTRACT(day FROM b.fecha)::int AS d,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.fecha BETWEEN p_a_desde AND p_a_hasta
                         AND (p_corte IS NULL OR b.fecha < p_a_hasta OR b.hr < p_corte)), 0) AS a,
                   COALESCE(sum(b.venta_total) FILTER (WHERE b.lfull), 0) AS l
            FROM bf b GROUP BY 1) r)
);
$$;

-- Solo el servidor (llave de servidor) puede ejecutarla.
REVOKE ALL ON FUNCTION rpt_ventas(date, date, date, date, integer, text[], date, text[], date, date) FROM PUBLIC;
REVOKE ALL ON FUNCTION rpt_ventas(date, date, date, date, integer, text[], date, text[], date, date) FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION rpt_ventas(date, date, date, date, integer, text[], date, text[], date, date) TO service_role;


NOTIFY pgrst, 'reload schema';
COMMIT;
