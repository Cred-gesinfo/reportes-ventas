SELECT CAST(generico AS CHAR) generico, CAST(linea AS CHAR) linea, CAST(ramo AS CHAR) ramo, CAST(categoria AS CHAR) categoria, CAST(tipo AS CHAR) tipo FROM (SELECT
    CONCAT(res.linea_cod, res.ramo_cod, res.cat_cod, res.tipo_cod) AS generico,
    res.desc_linea AS 'linea',
    res.desc_ramo AS 'ramo',
    res.desc_categoria AS 'categoria',
    res.desc_tipo AS 'tipo',
    res.seEntregaEnDomicilio,
    
    CASE
        WHEN res.linea_cod IN ('03', '06', '09', '10', '11', '16') THEN '.25'
        WHEN res.linea_cod = '04' THEN '.30'
        ELSE '.40'
    END AS 'Margennorm',
    
    CASE
        WHEN res.linea_cod IN ('03', '06', '09', '10', '11', '16') THEN '.15'
        WHEN res.linea_cod = '04' THEN '.20'
        ELSE '.25'
    END AS 'Margenries',
    
    /* Evaluación limpia sobre res.desc_categoria ya resuelta */
    CASE
        WHEN res.desc_categoria IN (
            'ANTECOMEDORES DE MADERA', 'ESTUFAS', 'REFRIGERADOR DE UNA Y DOS PUERTAS',
            'LAVADORAS AUTOMATICAS', 'LAVADORAS COMPACTAS Y SEMI-AUTOMATICAS',
            'SALAS', 'RECAMARAS', 'PANTALLA LED', 'AUDIO CASA',
            'ANTECOMEDORES TUBULARES', 'MUEBLES MULTIUSO', 'MUEBLES DE RECAMARA',
            'CAMAS', 'LITERAS', 'COCINAS INTEGRALES'
        ) THEN 1
        WHEN res.desc_categoria LIKE '%colchon%' THEN 1
        WHEN res.desc_categoria LIKE '%comput%' THEN 1
        WHEN res.desc_categoria LIKE '%celu%' THEN 1
        ELSE 0
    END AS 'Categoprior',
    
    CASE
        WHEN res.linea_cod IN ('01', '11', '17', '18', '19') THEN 0
        ELSE 1
    END AS 'prioridad linea'

FROM (
    SELECT
        a.linea AS linea_cod,
        a.ramo AS ramo_cod,
        a.categoria AS cat_cod,
        a.tipo AS tipo_cod,
        
        MAX(CASE WHEN o.ramo = '00' AND o.categoria = '00' AND o.tipo = '00' THEN o.descripcion END) AS desc_linea,
        MAX(CASE WHEN o.ramo = a.ramo AND o.categoria = '00' AND o.tipo = '00' THEN o.descripcion END) AS desc_ramo,
        MAX(CASE WHEN o.ramo = a.ramo AND o.categoria = a.categoria AND o.tipo = '00' THEN o.descripcion END) AS desc_categoria,
        MAX(CASE WHEN o.ramo = a.ramo AND o.categoria = a.categoria AND o.tipo = a.tipo THEN o.descripcion END) AS desc_tipo,
        
        MAX(CASE WHEN o.ramo = a.ramo AND o.categoria = a.categoria AND o.tipo = a.tipo THEN o.seEntregaEnDomicilio END) AS seEntregaEnDomicilio

    FROM articulos a



    LEFT JOIN orden_generico o ON o.linea = a.linea

    GROUP BY a.linea, a.ramo, a.categoria, a.tipo
) res

) q;