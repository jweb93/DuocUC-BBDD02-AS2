/* ==============================================================
   PRY2205 - Consulta de Bases de Datos - Semana 6
   Actividad sumativa: Insertando, eliminando y manipulando datos
   Conexión: PRY2205_ACTIVIDAD_S6 (usuario PRY2205.semana_6)
   Ejecutar cada caso por separado (seleccionar y F5)
   ============================================================== */


/* --------------------------------------------------------------
   CASO 1: Reportería de Clientes
   Tarjetas con mayor actividad durante el año calendario anterior al año de ejecución del proceso
   -------------------------------------------------------------- */
-- Se usa Trim() y NVL para corregir datos con espacios adicionales o registros sin algun dato.
-- El poblamiento incluyó caracteres no identificados de modo que se tuvo que usar caracter no especificado para la clausula where del tipo de tarjeta

select
    initcap(
        trim(
            trim(c.pnombre) ||
            NVL2(trim(c.appaterno), ' ' || trim(c.appaterno), null) ||
            NVL2(trim(c.apmaterno), ' ' || trim(c.apmaterno), null)
        )
    ) as "Nombre Cliente",
    lpad(to_char(c.numrun, 'FM99G999G999') || '-' || upper(c.dvrun), 13, ' ') as "RUT Cliente",
    to_char(c.fecha_inscripcion, 'MON-YYYY') as "Fecha Instripción",
    case
        when c.cod_region in (1, 2, 3, 4, 15) then 'Zona Norte'
        when c.cod_region in (5, 6, 7, 8, 13, 16) then 'Zona Centro'
        when c.cod_region in (9, 10, 11, 12, 14) then 'Zona Sur'
        else 'Sin Clasificar'
    end as "Zona cliente",
    tcl.nombre_tipo_cliente as "Tipo Cliente",
    ttc.nro_transacciones as "Transacciones",
    tc.nro_tarjeta as "Número tarjeta",
    lpad(to_char(tc.cupo_compra, 'FM$999G999G999'), 20, ' ') as "Cupo compra",
    lpad(to_char(tc.cupo_disp_compra, 'FM$999G999G999'), 20, ' ') as "Cupo disponible",
    case
        when (tc.cupo_compra <= 0 or tc.cupo_compra is null) then 0
        else round(100 * tc.cupo_disp_compra / tc.cupo_compra) 
    end as "Disponibilidad %" 
    
from tarjeta_cliente tc

    left join (
        select 
            nro_tarjeta,
            count(nro_transaccion) as nro_transacciones
        from transaccion_tarjeta_cliente
        where extract(year from fecha_transaccion) = extract(year from sysdate) - 1
        group by nro_tarjeta
    ) ttc on tc.nro_tarjeta = ttc.nro_tarjeta
    
    left join cliente c on tc.numrun = c.numrun
    left join tipo_cliente tcl on c.cod_tipo_cliente = tcl.cod_tipo_cliente

where
    tc.nro_tarjeta in (
        (select nro_tarjeta 
            from transaccion_tarjeta_cliente 
            group by nro_tarjeta 
            having count(nro_transaccion) >= &cantidad_minima_de_transacciones
        )
        intersect
        (select nro_tarjeta
        from transaccion_tarjeta_cliente 
        where cod_tptran_tarjeta in (select cod_tptran_tarjeta from tipo_transaccion_tarjeta where upper(nombre_tptran_tarjeta) in ('AVANCE EN EFECTIVO', 'SÚPER AVANCE EN EFECTIVO', 'S�PER AVANCE EN EFECTIVO'))
        )
    )

order by "Transacciones" desc, "Zona cliente" asc, "Nombre Cliente" asc
;


/* --------------------------------------------------------------
   CASO 2: Resumen de Compra
   generar anualmente información consolidada de sus clientes 
   -------------------------------------------------------------- */
-- No resulta clara la diferencia en las columnas monto_transaccion y monto_total_transaccion de la tabla transaccion_tarjeta_cliente. Tampoco se aclara
-- cual debe usarse en la suma del resumen. Probé con la primera pero los montos no coincidían. Probé con la segunda y ahí si coinciden asi que usé monto_total_transaccion
-- Se usa Trim() y NVL para corregir datos con espacios adicionales o registros sin algun dato.

-- Primero: limpiar la tabla resumen
delete from RESUMEN_COMPRA_AVANCE_PUNTOS;


-- Segundo: insertar los resultados del resumen
insert into RESUMEN_COMPRA_AVANCE_PUNTOS
select 
    lpad(to_char(c.numrun, 'FM09G999G999') || '-' || lower(c.dvrun), 13, ' ') as RUN_CLIENTE,
    initcap(
        trim(
            trim(c.pnombre) ||
            NVL2(trim(c.snombre), ' ' || trim(c.snombre), null) ||
            NVL2(trim(c.appaterno), ' ' || trim(c.appaterno), null) ||
            NVL2(trim(c.apmaterno), ' ' || trim(c.apmaterno), null)
        )
    ) as NOMBRE_CLIENTE,
    lpad(to_char(NVL(tc_ttc.sum_sum_monto_total_transaccion, 0), 'FM$999G999G999'), 16, ' ') as MONTO_COMPRAS_AVANCES,
    case
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) <=    99999 then 'SIN CATEGORIA'
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) <=  1000000 then 'BRONCE'
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) <=  4000000 then 'PLATA'
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) <=  8000000 then 'SILVER'
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) <= 15000000 then 'GOLD'
        when NVL(tc_ttc.sum_sum_monto_total_transaccion, 0) >  15000000 then 'PLATINUM'   
    end as CATEGORIZACION_CLIENTE,
    0 as PUNTOS
    
from 
    cliente c
    left join tarjeta_cliente tc on c.numrun = tc.numrun
    left join (
                select tc.numrun, sum(ttc.sum_monto_total_transaccion) as sum_sum_monto_total_transaccion
                from 
                    tarjeta_cliente tc
                    left join (select nro_tarjeta, sum(monto_total_transaccion) as sum_monto_total_transaccion
                                from transaccion_tarjeta_cliente where extract(year from fecha_transaccion) = extract(year from sysdate) - 1
                                group by nro_tarjeta
                    ) ttc on tc.nro_tarjeta = ttc.nro_tarjeta
                group by tc.numrun
    ) tc_ttc on c.numrun = tc_ttc.numrun

where 
    extract(year from fecha_inscripcion) between extract(year from sysdate) - 10 and extract(year from sysdate) - 1 -- condición periodo de inscripción
    and
    tc.numrun is not null -- condición de que debe registrar al menos 1 tarjeta
;


-- Tercero: consultar ordenando resultados:
select * from RESUMEN_COMPRA_AVANCE_PUNTOS 
order by NOMBRE_CLIENTE asc
;


/* --------------------------------------------------------------
   CASO 3: Cálculo de Puntos
   actualice los puntos de clientes almacenados previamente en la tabla RESUMEN_COMPRA_AVANCE_PUNTOS
   -------------------------------------------------------------- */
-- El calculo de puntos es a partir del total de transacciones del año calendario anterior. Este valor ya existe en la tabla creada por el Caso 2,
-- en el cual justamente se consideró el año anterior. Sin embargo, como es un caso a parte, y explicita la forma de cálculo, se volverá a obtener este monto.

-- Me parece más acertado redondear el resultado de monto_compras_avances/10000 y luego ponderar por 250 pues eso entregaría puntos solo por cada 10.000 estrictos cumplidos.
-- Al hacerlo de ese modo los puntos no coinciden con los de la imagen de la guia. Al cambiar el calculo por round((monto_compras_avances/10000)*250) los puntos
-- coinciden, sin embargo no me parece correcto ya que se estarían dando puntos fraccionados por compras que no alcanzan los 10000.

update RESUMEN_COMPRA_AVANCE_PUNTOS rcap
set puntos = round(((
                select sum(ttc.sum_monto_total_transaccion) as sum_sum_monto_total_transaccion
                from 
                    tarjeta_cliente tc
                    left join (select nro_tarjeta, sum(monto_total_transaccion) as sum_monto_total_transaccion
                                from transaccion_tarjeta_cliente where extract(year from fecha_transaccion) = extract(year from sysdate) - 1
                                group by nro_tarjeta
                    ) ttc on tc.nro_tarjeta = ttc.nro_tarjeta
                where tc.numrun = to_number(substr(replace(rcap.run_cliente, '.', ''), 1, 9)) -- acá ocurre la correlación
                group by tc.numrun
             ) / 10000) * 250)
where 
    to_number(substr(replace(rcap.run_cliente, '.', ''), 1, 9)) in (select distinct(numrun) from tarjeta_cliente where cupo_compra >= 1000000)
    and
    rcap.categorizacion_cliente != 'SIN CATEGORIA'
;



select * from RESUMEN_COMPRA_AVANCE_PUNTOS
order by nombre_cliente asc;
