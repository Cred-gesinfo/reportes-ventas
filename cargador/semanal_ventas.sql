-- Reportes semanales (Ventas 80-20 y Ventas-Inventario): venta por tienda, categoria y proveedor en un rango de fechas.
-- Misma logica de venta que web_ventas.sql: venta_total = venta CON intereses y sin IVA (total / 1.16), vtaretail = venta SIN intereses y sin IVA,
-- piezas = unidades, todo neto de cancelaciones (las bajas restan en la fecha de la baja).
-- La categoria es la descripcion de nivel categoria de orden_generico (tipo = '00'); el proveedor es 'P' + las 3 primeras letras/numeros del codigo del articulo.
-- Solo lectura. Compatible con MySQL antiguo (sin CTE ni funciones de ventana). Todo sale como texto (CAST ... AS CHAR) por el driver ODBC.
--
-- Marcadores que reemplaza el script (para probar en Navicat, cambialos a mano):
--   {{DESDE}}   primer dia (incluido)                          ej. 2026-11-01
--   {{HASTA1}}  dia siguiente al ultimo dia a incluir          ej. 2026-11-25
SELECT
    CAST(t.tienda AS CHAR) AS tienda,
    CAST(IFNULL(MAX(o.descripcion), 'SIN CATEGORIA') AS CHAR) AS categoria,
    CAST(CONCAT('P', LEFT(t.codigo, 3)) AS CHAR) AS proveedor,
    CAST(SUM(t.cantidad) AS CHAR) AS piezas,
    CAST(SUM(t.venta_total) AS CHAR) AS pesos,
    CAST(SUM(t.vtaretail) AS CHAR) AS retail
FROM (
    SELECT
        v.clave_muebleria AS tienda,
        a.linea AS linea,
        a.ramo AS ramo,
        a.categoria AS cat,
        m.codigo AS codigo,
        CAST(m.cantidad AS SIGNED) AS cantidad,
        ROUND(m.total / 1.16, 2) AS venta_total,
        CASE
            WHEN v.valor_venta - (SELECT SUM(me.total) FROM mercancia_venta me WHERE me.folio_venta = m.folio_venta) BETWEEN -100 AND 100 AND m.interes > 0
                THEN ROUND((m.total - m.interes) / 1.16, 2)
            WHEN v.valor_venta - (SELECT SUM(me.total) FROM mercancia_venta me WHERE me.folio_venta = m.folio_venta) BETWEEN -100 AND 100 AND d.interes_venta > 0
                THEN ROUND((m.total - (m.total / (v.valor_venta - d.interes_venta) * d.interes_venta)) / 1.16, 2)
            ELSE ROUND(m.total / 1.16, 2)
        END AS vtaretail
    FROM mercancia_venta AS m
    INNER JOIN ventas AS v ON m.folio_venta = v.folio_venta
    LEFT JOIN articulos AS a ON a.codigo = m.codigo
    LEFT JOIN credito AS d ON d.folio_venta = v.folio_venta
    WHERE v.fecha_venta >= '{{DESDE}}' AND v.fecha_venta < '{{HASTA1}}'
      AND v.valor_venta > 0
    GROUP BY m.codigo, m.folio_venta

    UNION ALL

    -- Cancelaciones (bajas): restan en la fecha de la baja.
    SELECT
        x.clave_muebleria AS tienda,
        tt.linea AS linea,
        tt.ramo AS ramo,
        tt.categoria AS cat,
        g.codigo AS codigo,
        CAST(g.cantidad AS SIGNED) * -1 AS cantidad,
        ROUND(g.total / 1.16, 2) * -1 AS venta_total,
        ROUND(IF(x.tipo_venta = '1I' AND p.responsable_cuenta <> 'U001', (g.total - g.interes) / 1.16, (g.total) / 1.16), 2) * -1 AS vtaretail
    FROM mercancia_venta AS g
    INNER JOIN ventas AS x ON g.folio_venta = x.folio_venta
    INNER JOIN baja ON baja.folio_venta = x.folio_venta
    LEFT JOIN articulos AS tt ON tt.codigo = g.codigo
    LEFT JOIN credito AS p ON p.folio_venta = x.folio_venta
    WHERE baja.fecha >= '{{DESDE}}' AND baja.fecha < '{{HASTA1}}'
      AND x.clave_situacion = 'B'
      AND x.valor_venta > 0
    GROUP BY g.codigo, g.folio_venta
) AS t
LEFT JOIN orden_generico AS o
       ON o.linea = t.linea AND o.ramo = t.ramo AND o.categoria = t.cat AND o.tipo = '00'
GROUP BY t.tienda, t.linea, t.ramo, t.cat, LEFT(t.codigo, 3)
