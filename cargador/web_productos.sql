SELECT a.codigo, CONCAT('P', LEFT(a.codigo, 3)) AS proveedor,
 CONCAT(a.linea,a.ramo,a.categoria,a.tipo) AS generico,
 a.marca,a.numero_parte,a.descripcion,a.costo_neto,a.precio_fabrica,a.precio_map,
 a.situacion,a.tasa_13,a.tasa_18,a.colores,a.categoria_web,a.subcategoria_web,
 a.descontinuado,a.clasificacion,a.observaciones,a.fecha_cambio,
 CASE WHEN a.precio_map<=500 THEN '1' WHEN a.precio_map<=1000 THEN '2'
 WHEN a.precio_map<=1500 THEN '3' WHEN a.precio_map<=2000 THEN '4'
 WHEN a.precio_map<=2500 THEN '5' WHEN a.precio_map<=3000 THEN '6'
 WHEN a.precio_map<=3500 THEN '7' WHEN a.precio_map<=4000 THEN '8'
 WHEN a.precio_map<=4500 THEN '9' WHEN a.precio_map<=5000 THEN '10'
 WHEN a.precio_map<=6000 THEN '11' WHEN a.precio_map<=7000 THEN '12'
 WHEN a.precio_map<=8000 THEN '13' WHEN a.precio_map<=9000 THEN '14'
 WHEN a.precio_map<=10000 THEN '15' WHEN a.precio_map<=12000 THEN '16'
 WHEN a.precio_map<=14000 THEN '17' WHEN a.precio_map<=16000 THEN '18'
 WHEN a.precio_map<=20000 THEN '19' ELSE '20' END AS id_rango,
 a.publicar AS para_web, oe.descripcion_corta
FROM articulos a LEFT JOIN articulos_especificaciones oe ON oe.codigo=a.codigo
WHERE EXISTS (SELECT 1 FROM inventario_fisico ifi WHERE ifi.codigo=a.codigo)
 OR EXISTS (SELECT 1 FROM mercancia_venta m INNER JOIN ventas v ON v.folio_venta=m.folio_venta WHERE m.codigo=a.codigo AND v.fecha_venta>=DATE_SUB(CURRENT_DATE,INTERVAL 3 YEAR))
 OR EXISTS (SELECT 1 FROM articulo_pedido ap INNER JOIN pedidos p ON p.folio_pedido=ap.folio_pedido WHERE ap.codigo=a.codigo AND ap.back_order>0 AND p.cancelado=0);
