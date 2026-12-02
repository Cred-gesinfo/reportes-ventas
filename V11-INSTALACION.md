# V11 Proveedores (prueba inicial)
1. Ejecutar supabase/migracion_v11.sql en Supabase SQL Editor.
2. Copiar los siete archivos nuevos del cargador: subir_proveedores.ps1, web_proveedores.sql, v11_genericos.sql, v11_productos.sql, web_proveedores_compras.sql, web_proveedores_ventas.sql, web_proveedores_inventario.sql. No reemplazar web_genericos.sql existente. Mantener web_config.json privado.
3. Ejecutar .\subir_proveedores.ps1 -DryRun. Revisar cantidades y errores. Después ejecutar sin DryRun. La carga completa se hace por mes; no programar por hora hasta medir duración.
4. Subir el proyecto a GitHub y comprobar compilación Vercel. Entrar como dueño o comercial con permiso proveedores.
5. Validar contra Power BI un proveedor y un mes antes de usar en producción.

Compras por proveedor de recepción; ventas, inventario y devoluciones por prefijo del código. Todas las tiendas en ventas, inventario global con filtros V10. Costo neto de artículos dividido por 1.16 según lógica de costos V10; confirmar que incluye IVA. Devoluciones ABS(unidades). Histórico: año actual y dos anteriores. Desplazamiento últimos meses cerrados, incluidos ceros. Exportación CSV compatible con Excel. Catálogo propio completo para no excluir artículos históricos. Tablas aisladas por corte, publicación al terminar. No modifica ventas existentes. No se ha ejecutado contra MySQL/Supabase ni compilado con dependencias Next.
