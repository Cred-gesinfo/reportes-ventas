-- Reporte semanal Ventas-Inventario: inventario ACTUAL disponible y su valor de contado, por categoria y proveedor.
-- Misma base y mismos filtros que 13_inv_actual.sql (inventario_fisico, sin TK, TS, TD12, TD05, codigos de 6 caracteres).
-- disponible = exhibicion + bodega en tiendas (TC) y distribuidores (TD); en otras ubicaciones, la cantidad.
-- Valor de contado de cada pieza:
--   * si el codigo tiene promocion vigente regular, sin contar Meses Sin Intereses ni Sobre Pedido (la logica de 16_promos_vigentes.sql, mas que ya haya empezado: vigencia_inicial <= hoy): su precio contado_pesos (valor_promo)
--   * si no aparece en ninguna promocion: el precio_map del catalogo, que SI trae IVA (valor_map)
-- Si el codigo tiene varias promociones regulares vigentes (sin Meses Sin Intereses ni Sobre Pedido) se toma la de MENOR precio: es el precio de contado
-- (comprobado contra el Excel en los codigos de MUEBLES SAMAR, donde la otra promocion es el 85% del MAP y la de contado el 80%).
-- Las dos sumas salen separadas para que el script les quite el IVA y deje el "Inv contado" sin IVA; el P.P.P. se lo vuelve a poner.
-- Solo lectura. Todo como texto (CAST ... AS CHAR) por el driver ODBC.
SELECT
    CAST(IFNULL(MAX(o.descripcion), 'SIN CATEGORIA') AS CHAR) AS categoria,
    CAST(CONCAT('P', LEFT(t.codigo, 3)) AS CHAR) AS proveedor,
    CAST(SUM(t.disponible) AS CHAR) AS piezas,
    CAST(SUM(CASE WHEN t.contado_promo > 0 THEN t.disponible * t.contado_promo ELSE 0 END) AS CHAR) AS valor_promo,
    CAST(SUM(CASE WHEN t.contado_promo > 0 THEN 0 ELSE t.disponible * IFNULL(t.precio_map, 0) END) AS CHAR) AS valor_map
FROM (
    SELECT
        i.codigo AS codigo,
        a.linea AS linea,
        a.ramo AS ramo,
        a.categoria AS cat,
        a.precio_map AS precio_map,
        pr.contado_promo AS contado_promo,
        CASE
            WHEN i.ubicacion LIKE 'TD%' OR i.ubicacion LIKE 'TC%' THEN i.exhibicion + i.bodega
            ELSE i.cantidad
        END AS disponible
    FROM inventario_fisico AS i
    LEFT JOIN articulos AS a ON a.codigo = i.codigo
    LEFT JOIN (
        /* Promocion regular vigente (NO Meses Sin Intereses y NO Sobre Pedido): precio de contado = el menor */
        SELECT
            pt.codigo AS codigo,
            MIN(CASE WHEN pt.descripcion NOT LIKE '%MESES SIN INTERESES%' AND UPPER(pt.descripcion) NOT LIKE '%SOBRE PEDIDO%' AND pt.contado_pesos > 0 THEN pt.contado_pesos END) AS contado_promo
        FROM promociones_tiendas AS pt
        WHERE pt.vigencia_final > CURRENT_DATE
          AND pt.vigencia_inicial <= CURRENT_DATE
          AND pt.tipo = 0
          AND pt.clave_muebleria = 'TC*'
          AND EXISTS (
              SELECT 1
              FROM inventario_fisico i2
              WHERE i2.codigo = pt.codigo
                AND i2.cantidad > 0
          )
        GROUP BY pt.codigo
        HAVING contado_promo IS NOT NULL
    ) AS pr ON pr.codigo = i.codigo
    WHERE i.cantidad > 0
      AND i.ubicacion NOT IN ('TK', 'TS', 'TD12', 'TD05')
      AND CHAR_LENGTH(i.codigo) = 6
) AS t
LEFT JOIN orden_generico AS o
       ON o.linea = t.linea AND o.ramo = t.ramo AND o.categoria = t.cat AND o.tipo = '00'
GROUP BY t.linea, t.ramo, t.cat, LEFT(t.codigo, 3)
