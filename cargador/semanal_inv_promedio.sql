-- Reporte semanal Ventas-Inventario: inventario PROMEDIO (en piezas) por categoria y proveedor, para la rotacion.
-- Se calcula como en 20_Inventarioinic.sql: el inventario de cada inicio de mes se reconstruye hacia atras a partir del inventario actual
--   inventario al inicio de mes = inventario actual + salidas/traspasos (S, T) posteriores - demas movimientos posteriores (entradas, etc.)
-- pero acotado a los ULTIMOS 12 INICIOS DE MES (en lugar de 36). El promedio es la suma de esos 12 inventarios entre 12.
-- Rotacion (veces al anio) = piezas vendidas en los ultimos 12 meses / inventario promedio; rotacion en meses = 12 / veces.
-- Mismos filtros de ubicacion que el inventario actual (sin TK, TS, TD12, TD05) para que las cifras sean comparables.
-- Siempre se calcula a "hoy" (CURDATE), porque parte del inventario actual.
-- Solo lectura. Todo como texto (CAST ... AS CHAR) por el driver ODBC.
SELECT
    CAST(IFNULL(MAX(o.descripcion), 'SIN CATEGORIA') AS CHAR) AS categoria,
    CAST(CONCAT('P', LEFT(x.codigo, 3)) AS CHAR) AS proveedor,
    CAST(SUM(x.unidades) / 12 AS CHAR) AS inv_prom
FROM (
    /* 1) Inventario actual: el mismo en cada uno de los 12 inicios de mes (por eso va multiplicado por 12) */
    SELECT
        i.codigo AS codigo,
        SUM(
            CASE
                WHEN i.ubicacion = 'TC43' THEN i.cantidad
                WHEN i.ubicacion LIKE 'TD%' OR i.ubicacion LIKE 'TC%' THEN i.exhibicion + i.bodega
                ELSE i.cantidad
            END
        ) * 12 AS unidades
    FROM inventario_fisico AS i
    WHERE CHAR_LENGTH(i.codigo) = 6
      AND i.cantidad > 0
      AND i.ubicacion NOT IN ('TK', 'TS', 'TD12', 'TD05')
    GROUP BY i.codigo

    UNION ALL

    /* 2) Salidas y traspasos (S, T) despues de cada inicio de mes: ese inventario era mayor, se suman */
    SELECT
        f.codigo AS codigo,
        SUM(f.unidades) AS unidades
    FROM (
        SELECT DATE_ADD(LAST_DAY(CURDATE()) + INTERVAL 1 DAY - INTERVAL 1 MONTH, INTERVAL -(u.n + d.n * 10) MONTH) AS fecha_mes
        FROM (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) u
        CROSS JOIN (SELECT 0 AS n UNION ALL SELECT 1) d
        WHERE (u.n + d.n * 10) <= 11
    ) m
    INNER JOIN fisico f ON f.fecha >= m.fecha_mes
    WHERE f.fecha >= DATE_ADD(LAST_DAY(CURDATE()) + INTERVAL 1 DAY - INTERVAL 1 MONTH, INTERVAL -11 MONTH)
      AND CHAR_LENGTH(f.codigo) = 6
      AND f.tienda1 NOT IN ('TK', 'TS', 'TD12', 'TD05')
      AND f.tipo_movimiento IN ('S', 'T')
    GROUP BY f.codigo

    UNION ALL

    /* 3) Los demas movimientos (entradas, etc.) despues de cada inicio de mes: ese inventario era menor, se restan */
    SELECT
        f.codigo AS codigo,
        SUM(f.unidades) * -1 AS unidades
    FROM (
        SELECT DATE_ADD(LAST_DAY(CURDATE()) + INTERVAL 1 DAY - INTERVAL 1 MONTH, INTERVAL -(u.n + d.n * 10) MONTH) AS fecha_mes
        FROM (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9) u
        CROSS JOIN (SELECT 0 AS n UNION ALL SELECT 1) d
        WHERE (u.n + d.n * 10) <= 11
    ) m
    INNER JOIN fisico f ON f.fecha >= m.fecha_mes
    WHERE f.fecha >= DATE_ADD(LAST_DAY(CURDATE()) + INTERVAL 1 DAY - INTERVAL 1 MONTH, INTERVAL -11 MONTH)
      AND CHAR_LENGTH(f.codigo) = 6
      AND f.tienda1 NOT IN ('TK', 'TS', 'TD12', 'TD05')
      AND f.tipo_movimiento NOT IN ('S', 'T')
    GROUP BY f.codigo
) AS x
LEFT JOIN articulos AS a ON a.codigo = x.codigo
LEFT JOIN orden_generico AS o
       ON o.linea = a.linea AND o.ramo = a.ramo AND o.categoria = a.categoria AND o.tipo = '00'
GROUP BY a.linea, a.ramo, a.categoria, LEFT(x.codigo, 3)
