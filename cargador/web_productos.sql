-- ODBC: devolver todos los campos como texto para evitar desbordamientos.
SELECT
    CAST(a.codigo AS CHAR) AS codigo,
    CAST(CONCAT('P', LEFT(a.codigo, 3)) AS CHAR) AS proveedor,
    CAST(CONCAT(a.linea,a.ramo,a.categoria,a.tipo) AS CHAR) AS generico,
    CAST(a.marca AS CHAR) AS marca,
    CAST(a.numero_parte AS CHAR) AS numero_parte,
    CAST(a.descripcion AS CHAR) AS descripcion,
    CAST(a.costo_neto AS CHAR) AS costo_neto,
    CAST(a.precio_fabrica AS CHAR) AS precio_fabrica,
    CAST(a.precio_map AS CHAR) AS precio_map,
    CAST(a.situacion AS CHAR) AS situacion,
    CAST(a.tasa_13 AS CHAR) AS tasa_13,
    CAST(a.tasa_18 AS CHAR) AS tasa_18,
    CAST(a.colores AS CHAR) AS colores,
    CAST(a.categoria_web AS CHAR) AS categoria_web,
    CAST(a.subcategoria_web AS CHAR) AS subcategoria_web,
    CAST(a.descontinuado AS CHAR) AS descontinuado,
    CAST(a.clasificacion AS CHAR) AS clasificacion,
    CAST(a.observaciones AS CHAR) AS observaciones,
    CAST(a.fecha_cambio AS CHAR) AS fecha_cambio,
    CAST(CASE WHEN a.precio_map<=500 THEN '1' WHEN a.precio_map<=1000 THEN '2'
 WHEN a.precio_map<=1500 THEN '3' WHEN a.precio_map<=2000 THEN '4'
 WHEN a.precio_map<=2500 THEN '5' WHEN a.precio_map<=3000 THEN '6'
 WHEN a.precio_map<=3500 THEN '7' WHEN a.precio_map<=4000 THEN '8'
 WHEN a.precio_map<=4500 THEN '9' WHEN a.precio_map<=5000 THEN '10'
 WHEN a.precio_map<=6000 THEN '11' WHEN a.precio_map<=7000 THEN '12'
 WHEN a.precio_map<=8000 THEN '13' WHEN a.precio_map<=9000 THEN '14'
 WHEN a.precio_map<=10000 THEN '15' WHEN a.precio_map<=12000 THEN '16'
 WHEN a.precio_map<=14000 THEN '17' WHEN a.precio_map<=16000 THEN '18'
 WHEN a.precio_map<=20000 THEN '19' ELSE '20' END AS CHAR) AS id_rango,
    CAST(a.publicar AS CHAR) AS para_web,
    CAST(oe.descripcion_corta AS CHAR) AS descripcion_corta
FROM articulos a LEFT JOIN articulos_especificaciones oe ON oe.codigo=a.codigo
WHERE EXISTS (SELECT 1 FROM inventario_fisico ifi WHERE ifi.codigo=a.codigo)
 OR EXISTS (SELECT 1 FROM mercancia_venta m INNER JOIN ventas v ON v.folio_venta=m.folio_venta WHERE m.codigo=a.codigo AND v.fecha_venta>=DATE_SUB(CURRENT_DATE,INTERVAL 3 YEAR))
 OR EXISTS (SELECT 1 FROM articulo_pedido ap INNER JOIN pedidos p ON p.folio_pedido=ap.folio_pedido WHERE ap.codigo=a.codigo AND ap.back_order>0 AND p.cancelado=0);
