-- Consultas de la web. Una sola llamada devuelve todo el reporte como JSON.
-- A = periodo actual, L = periodo comparable (anio pasado). Solo se ejecutan desde el servidor de la web (llave de servidor).
--
--   p_a_desde / p_a_hasta   rango actual (incluidos)
--   p_l_desde / p_l_hasta   rango comparable (incluidos)
--   p_corte                 si no es NULL, el ULTIMO dia de cada rango solo cuenta horas menores a este valor
--   p_tiendas               NULL = todas; o arreglo de claves (para gerentes)
--   p_l_fin                 fin del periodo COMPLETO del anio pasado (cuota, meta por hora y grafica). NULL = p_l_hasta
--   p_formas                NULL = todas las formas de pago; o ej. ARRAY['Contado'] (filtro del reporte)
--   p_c_desde / p_c_hasta   periodo de la CUOTA y de la meta por hora, si debe ser distinto al comparativo
--                           (Dia: siempre el mismo dia de la semana del anio pasado, se compare a fechas o a dias). NULL = el de p_l_*
-- Las tiendas con activa = false (cerradas, ej. TC29 Cardel) se excluyen de todo.
--
-- Devuelve: total {a,l (comparativo), ua,ul (piezas), ta,tl (tickets), ca,cl (clientes distintos por cuenta)},
--   cuota (anio pasado COMPLETO, sin corte de hora), tiendas, vendedores, categorias, dias (por dia del mes),
--   horas (a = este anio hasta el corte; l = anio pasado de ESE dia completo = meta de la hora),
--   meses (venta por mes: a, l = mes completo anio pasado, lc = anio pasado a la misma fecha),
--   formas (SIN filtro de forma de pago: a, l, c = cuota de cada forma, para mostrar siempre el detalle y las cuotas).
DROP FUNCTION IF EXISTS rpt_ventas(date, date, date, date, integer, text[]);
DROP FUNCTION IF EXISTS rpt_ventas(date, date, date, date, integer, text[], date);
DROP FUNCTION IF EXISTS rpt_ventas(date, date, date, date, integer, text[], date, text[]);
DROP FUNCTION IF EXISTS rpt_ventas(date, date, date, date, integer, text[], date, text[], date, date);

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

-- ============================================================
-- Indicadores operativos por tienda (pestana "Indicadores"): replica el reporte mensual que se manda a las tiendas.
--   p_desde / p_hasta     mes en curso hasta el dia elegido (normalmente ayer)
--   p_l_desde / p_l_hasta MES COMPLETO del anio pasado (columna "Total 2025")
--   p_tiendas             NULL = todas; o arreglo de claves
-- Formas de pago como en el reporte: Contado (0E,0T,0D), Credito directo (1D), Credibips (U001), Institucional (1I).
-- Devuelve: plantilla y m2 (suma de las tiendas elegidas), total, formas y vendedores con: a/l (venta), ua/ul (unidades),
--           ta/tl (tickets) y, por vendedor, ac / ai = venta de contado / institucional de este anio (para "% part").
-- ============================================================
DROP FUNCTION IF EXISTS rpt_indicadores(date, date, date, date, text[]);
CREATE OR REPLACE FUNCTION rpt_indicadores(
    p_desde date, p_hasta date, p_l_desde date, p_l_hasta date, p_tiendas text[] DEFAULT NULL
) RETURNS jsonb
LANGUAGE sql STABLE
AS $$
WITH x AS (
    SELECT
        CASE WHEN d.fecha BETWEEN p_desde AND p_hasta THEN 'a' ELSE 'l' END AS per,
        CASE
            WHEN d.tipo_venta IN ('0E', '0T', '0D') THEN 'Contado'
            WHEN d.tipo_venta = '1D'                THEN 'Credito directo'
            WHEN d.tipo_venta = 'U001'              THEN 'Credibips'
            WHEN d.tipo_venta = '1I'                THEN 'Institucional'
            ELSE 'Otro'
        END AS forma,
        d.clave_vendedor AS vend,
        d.venta_total,
        d.cantidad,
        CASE WHEN NOT d.es_baja THEN d.folio_venta END AS folio
    FROM ventas_detalle d
    LEFT JOIN tiendas ti ON ti.clave = d.clave_muebleria
    WHERE (d.fecha BETWEEN p_desde AND p_hasta OR d.fecha BETWEEN p_l_desde AND p_l_hasta)
      AND COALESCE(ti.activa, true)
      AND (p_tiendas IS NULL OR d.clave_muebleria = ANY (p_tiendas))
), sel AS (
    SELECT t.* FROM tiendas t
    WHERE t.activa AND (p_tiendas IS NULL OR t.clave = ANY (p_tiendas))
)
SELECT jsonb_build_object(
    'plantilla', (SELECT sum(plantilla) FROM sel),
    'm2',        (SELECT sum(m2_exhibicion) FROM sel),
    'tiendas',   (SELECT COALESCE(jsonb_agg(jsonb_build_object('clave', clave, 'nombre', nombre) ORDER BY clave), '[]'::jsonb) FROM sel),
    'total', (
        SELECT jsonb_build_object(
            'a',  COALESCE(sum(venta_total) FILTER (WHERE per = 'a'), 0),
            'l',  COALESCE(sum(venta_total) FILTER (WHERE per = 'l'), 0),
            'ua', COALESCE(sum(cantidad)    FILTER (WHERE per = 'a'), 0),
            'ul', COALESCE(sum(cantidad)    FILTER (WHERE per = 'l'), 0),
            'ta', count(DISTINCT folio)     FILTER (WHERE per = 'a'),
            'tl', count(DISTINCT folio)     FILTER (WHERE per = 'l'),
            'ac', COALESCE(sum(venta_total) FILTER (WHERE per = 'a' AND forma = 'Contado'), 0),
            'ai', COALESCE(sum(venta_total) FILTER (WHERE per = 'a' AND forma = 'Institucional'), 0))
        FROM x),
    'formas', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.orden), '[]'::jsonb) FROM (
            SELECT x.forma AS nombre,
                   CASE x.forma WHEN 'Contado' THEN 1 WHEN 'Credito directo' THEN 2 WHEN 'Credibips' THEN 3 WHEN 'Institucional' THEN 4 ELSE 5 END AS orden,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a'), 0) AS a,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'l'), 0) AS l,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'a'), 0) AS ua,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'l'), 0) AS ul,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'a') AS ta,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'l') AS tl
            FROM x GROUP BY x.forma) r),
    'vendedores', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.nombre), '[]'::jsonb) FROM (
            SELECT COALESCE(x.vend, '') AS clave,
                   COALESCE(v.nombre, CASE WHEN x.vend IS NULL THEN 'SIN VENDEDOR' ELSE 'Vendedor ' || x.vend END) AS nombre,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a'), 0) AS a,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'l'), 0) AS l,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'a'), 0) AS ua,
                   COALESCE(sum(x.cantidad)    FILTER (WHERE x.per = 'l'), 0) AS ul,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'a') AS ta,
                   count(DISTINCT x.folio)     FILTER (WHERE x.per = 'l') AS tl,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a' AND x.forma = 'Contado'), 0)       AS ac,
                   COALESCE(sum(x.venta_total) FILTER (WHERE x.per = 'a' AND x.forma = 'Institucional'), 0) AS ai
            FROM x LEFT JOIN vendedores v ON v.clave_vendedor = x.vend
            GROUP BY x.vend, v.nombre) r)
);
$$;
REVOKE ALL ON FUNCTION rpt_indicadores(date, date, date, date, text[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION rpt_indicadores(date, date, date, date, text[]) FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION rpt_indicadores(date, date, date, date, text[]) TO service_role;

-- ============================================================
-- Detalle DIA POR DIA de un vendedor (pestana Mes: al tocar un vendedor).
--   p_vend      clave del vendedor ('' o NULL = ventas sin vendedor)
--   p_a_desde / p_a_hasta   del dia 1 del mes al dia elegido
--   p_l_desde / p_l_hasta   mismo rango del anio pasado (a fechas iguales; con corte de hora si el ultimo dia es hoy)
--   p_l_fin                 fin del mes COMPLETO del anio pasado (cuota)
-- Devuelve dias[{d, a, ua, ta, l, ul, tl, lc}] por dia del mes (a = este anio; l = anio pasado de ese dia COMPLETO;
-- lc = anio pasado comparable) y total {a, ua, ta, lc, ulc, tlc, cuota}.
-- ============================================================
DROP FUNCTION IF EXISTS rpt_vendedor_dias(text, date, date, date, date, date, integer, text[], text[]);
CREATE OR REPLACE FUNCTION rpt_vendedor_dias(
    p_vend text,
    p_a_desde date, p_a_hasta date,
    p_l_desde date, p_l_hasta date, p_l_fin date,
    p_corte integer DEFAULT NULL,
    p_tiendas text[] DEFAULT NULL,
    p_formas text[] DEFAULT NULL
) RETURNS jsonb
LANGUAGE sql STABLE
AS $$
WITH b AS (
    SELECT
        d.fecha,
        d.venta_total,
        d.cantidad,
        CASE WHEN NOT d.es_baja THEN d.folio_venta END AS folio,
        (d.fecha BETWEEN p_a_desde AND p_a_hasta
            AND (p_corte IS NULL OR d.fecha < p_a_hasta OR d.hr < p_corte)) AS ina,
        (d.fecha BETWEEN p_l_desde AND p_l_hasta
            AND (p_corte IS NULL OR d.fecha < p_l_hasta OR d.hr < p_corte)) AS inc,
        (d.fecha BETWEEN p_l_desde AND p_l_fin) AS inl
    FROM ventas_detalle d
    LEFT JOIN formas_pago f ON f.tipo_venta = d.tipo_venta
    LEFT JOIN tiendas ti    ON ti.clave = d.clave_muebleria
    WHERE COALESCE(d.clave_vendedor, '') = COALESCE(p_vend, '')
      AND (d.fecha BETWEEN p_a_desde AND p_a_hasta OR d.fecha BETWEEN p_l_desde AND p_l_fin)
      AND COALESCE(ti.activa, true)
      AND (p_tiendas IS NULL OR d.clave_muebleria = ANY (p_tiendas))
      AND (p_formas IS NULL OR COALESCE(f.forma_pago, 'Otro') = ANY (p_formas))
)
SELECT jsonb_build_object(
    'dias', (
        SELECT COALESCE(jsonb_agg(r ORDER BY r.d), '[]'::jsonb) FROM (
            SELECT EXTRACT(day FROM fecha)::int AS d,
                   COALESCE(sum(venta_total) FILTER (WHERE ina), 0) AS a,
                   COALESCE(sum(cantidad)    FILTER (WHERE ina), 0) AS ua,
                   count(DISTINCT folio)     FILTER (WHERE ina)     AS ta,
                   COALESCE(sum(venta_total) FILTER (WHERE inl), 0) AS l,
                   COALESCE(sum(cantidad)    FILTER (WHERE inl), 0) AS ul,
                   count(DISTINCT folio)     FILTER (WHERE inl)     AS tl,
                   COALESCE(sum(venta_total) FILTER (WHERE inc), 0) AS lc
            FROM b GROUP BY 1) r),
    'total', (
        SELECT jsonb_build_object(
            'a',     COALESCE(sum(venta_total) FILTER (WHERE ina), 0),
            'ua',    COALESCE(sum(cantidad)    FILTER (WHERE ina), 0),
            'ta',    count(DISTINCT folio)     FILTER (WHERE ina),
            'lc',    COALESCE(sum(venta_total) FILTER (WHERE inc), 0),
            'ulc',   COALESCE(sum(cantidad)    FILTER (WHERE inc), 0),
            'tlc',   count(DISTINCT folio)     FILTER (WHERE inc),
            'cuota', COALESCE(sum(venta_total) FILTER (WHERE inl), 0))
        FROM b)
);
$$;
REVOKE ALL ON FUNCTION rpt_vendedor_dias(text, date, date, date, date, date, integer, text[], text[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION rpt_vendedor_dias(text, date, date, date, date, date, integer, text[], text[]) FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION rpt_vendedor_dias(text, date, date, date, date, date, integer, text[], text[]) TO service_role;
