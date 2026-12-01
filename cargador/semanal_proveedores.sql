-- Reportes semanales: nombre (razon social) de cada proveedor. La clave del proveedor es 'P' + las 3 primeras posiciones del codigo del articulo.
SELECT
    CAST(codigo_proveedor AS CHAR) AS codigo_proveedor,
    CAST(razon_social AS CHAR) AS razon_social
FROM proveedores
