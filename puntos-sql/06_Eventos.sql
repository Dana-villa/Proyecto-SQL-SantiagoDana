use ecommerce_proyecto;
set global event_scheduler = on;


create table cupones_cumpleanios (
    id_cupon int auto_increment primary key,
    id_cliente int not null,
    codigo_cupon varchar(50) not null,
    fecha_emision timestamp default current_timestamp(),
    utilizado bool default false,
    foreign key (id_cliente) references clientes(id_cliente)
);

create table ranking_productos_populares (
    id_ranking int auto_increment primary key,
    id_producto int not null,
    posicion int not null,
    total_ventas_periodo int not null,
    fecha_actualizacion timestamp default current_timestamp(),
    foreign key (id_producto) references productos(id_producto)
);

create table kpis_mensuales (
    id_kpi int auto_increment primary key,
    mes_evaluado varchar(7) not null, -- formato 'YYYY-MM'
    total_facturado decimal(14,2) not null,
    cantidad_ordenes int not null,
    ticket_promedio decimal(10,2) not null,
    clientes_nuevos int not null,
    fecha_calculo timestamp default current_timestamp()
);

create table carritos_compra (
    id_carrito int auto_increment primary key,
    id_cliente int not null,
    fecha_creacion timestamp default current_timestamp(),
    ultima_actualizacion timestamp default current_timestamp() on update current_timestamp(),
    foreign key (id_cliente) references clientes(id_cliente)
);

create table vm_ventas_por_categoria (
    id_categoria int primary key,
    nombre_categoria varchar(100),
    total_ventas_acumuladas decimal(12,2),
    ultima_actualizacion timestamp default current_timestamp(),
    foreign key (id_categoria) references categorias(id_categoria)
);

create table historial_tamano_db (
    id_registro int auto_increment primary key,
    esquema_nombre varchar(100) not null,
    tamano_megabytes decimal(10,2) not null,
    fecha_medicion timestamp default current_timestamp()
);


-- DANA
-- Evento 2: Depuración de carritos abandonados viejos
DROP EVENT IF EXISTS evt_cleanup_temp_tables_daily;
DELIMITER //
CREATE EVENT evt_cleanup_temp_tables_daily 
ON SCHEDULE EVERY 1 DAY 
DO 
BEGIN
    -- Primero eliminamos los detalles huérfanos para evitar errores de clave foránea
    DELETE FROM detalle_ventas 
    WHERE id_venta IN (
        SELECT id_venta 
        FROM ventas 
        WHERE estado = 'pago pendiente' AND fecha_venta < NOW() - INTERVAL 3 DAY
    );

    -- Ahora eliminamos de forma segura las cabeceras de las ventas pendientes
    DELETE FROM ventas 
    WHERE estado = 'pago pendiente' AND fecha_venta < NOW() - INTERVAL 3 DAY;
END //
DELIMITER ;


-- Evento 5: Recálculo general nocturno de categorías RFM de fidelidad
DROP EVENT IF EXISTS evt_recalculate_customer_loyalty_tiers_nightly;
DELIMITER //
CREATE EVENT evt_recalculate_customer_loyalty_tiers_nightly 
ON SCHEDULE EVERY 1 DAY 
DO 
BEGIN
    -- Genera un reporte automatizado en la tabla de logs con el cliente con mayor volumen financiero acumulado
    INSERT INTO logs(message, id_cat_logs)
    SELECT 
        CONCAT('Cierre RFM Diario - Cliente VIP destacado: ID [', c.id_cliente, '] ', c.nombre, ' ', c.apellido, ' con un gasto total histórico calculado de $', SUM(dv.cantidad * dv.precio_unitario_congelado)),
        2 -- Categoría: ventas | actualizaciones
    FROM clientes c
    JOIN ventas v ON c.id_cliente = v.id_cliente
    JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
    WHERE v.estado != 'cancelado'
    GROUP BY c.id_cliente, c.nombre, c.apellido
    ORDER BY SUM(dv.cantidad * dv.precio_unitario_congelado) DESC
    LIMIT 1;
END //
DELIMITER ;


-- Evento 8: Desactivar cuentas sin compras hechas en más de un año completo
DROP EVENT IF EXISTS evt_suspend_inactive_accounts_quarterly;
DELIMITER //
CREATE EVENT evt_suspend_inactive_accounts_quarterly 
ON SCHEDULE EVERY 1 QUARTER 
DO 
BEGIN
    -- Registra una alerta de auditoría con los correos de los clientes que llevan más de 1 año sin interactuar ni comprar
    INSERT INTO logs(message, id_cat_logs)
    SELECT 
        CONCAT('Alerta de Inactividad - El cliente ID [', c.id_cliente, '] ', c.nombre, ' (', c.email, ') no ha registrado compras en el último año.'),
        6 -- Categoría: clientes | alertas
    FROM clientes c
    WHERE c.id_cliente NOT IN (
        SELECT DISTINCT id_cliente 
        FROM ventas 
        WHERE fecha_venta >= NOW() - INTERVAL 1 YEAR
    );
END //
DELIMITER ;


-- SANTIAGO
-- 11.

/* evaluará el día de su registro pero se crearia otro row de fecha de cumpleaños y se pondria en su lugar */
drop event if exists evt_send_birthday_greetings_daily;

delimiter //

create event evt_send_birthday_greetings_daily
on schedule every 1 day
starts current_timestamp + interval 1 day
do
begin
    insert into cupones_cumpleanios (id_cliente, codigo_cupon)
    select 
        id_cliente, 
        concat('HB-', id_cliente, '-', year(current_date()))
    from clientes
    where month(fecha_registro) = month(current_date()) 
      and day(fecha_registro) = day(current_date());

    insert into logs (message, id_cat_logs)
    values (
        concat('proceso diario exitoso: se han generado los cupones de descuento para los cumpleañeros del día ', current_date()),
        1
    );
end //

delimiter ;


-- 12. 

drop event if exists evt_update_product_rankings_hourly;

delimiter //

create event evt_update_product_rankings_hourly
on schedule every 1 hour
do
begin
    truncate table ranking_productos_populares;
    
    set @posicion := 0;
    insert into ranking_productos_populares (id_producto, posicion, total_ventas_periodo)
    select 
        dv.id_producto,
        (@posicion := @posicion + 1) as rank_pos,
        sum(dv.cantidad) as total_vendido
    from detalle_ventas dv
    join ventas v on dv.id_venta = v.id_venta
    where v.estado not in ('cancelado')
    group by dv.id_producto
    order by total_vendido desc
    limit 10;
end //

delimiter ;

-- 13.
drop event if exists evt_backup_critical_tables_daily;

delimiter //

create event evt_backup_critical_tables_daily
on schedule every 1 day
starts date_add(concat(current_date(), ' 23:00:00'), interval 1 day)
do
begin
    declare total_clientes int;
    declare total_ventas int;
    
    select count(*) into total_clientes from clientes;
    select count(*) into total_ventas from ventas;
    
    insert into logs (message, id_cat_logs)
    values (
        concat('punto de control pre-backup nocturno: tablas estables. total clientes: ', total_clientes, ' | total ventas: ', total_ventas),
        1
    );
end //

delimiter ;

-- 14.

drop event if exists evt_clear_abandoned_carts_daily;

delimiter //

create event evt_clear_abandoned_carts_daily
on schedule every 1 day
do
begin
    declare carritos_borrados int;
    
    select count(*) into carritos_borrados 
    from carritos_compra 
    where timestampdiff(hour, ultima_actualizacion, current_timestamp()) > 72;
    
    delete from carritos_compra 
    where timestampdiff(hour, ultima_actualizacion, current_timestamp()) > 72;
    
    if carritos_borrados > 0 then
        insert into logs (message, id_cat_logs)
        values (
            concat('mantenimiento de carritos: se han purgado ', carritos_borrados, ' carritos abandonados por inactividad (+72h)'),
            1
        );
    end if;
end //

delimiter ;

-- 15.
drop event if exists evt_calculate_monthly_kpis;

delimiter //

create event evt_calculate_monthly_kpis
on schedule every 1 month
starts date_add(date_add(last_day(current_date()), interval 1 day), interval '00:01:00' hour_second)
do
begin
    declare v_mes_pasado varchar(7);
    declare v_total_dinero decimal(14,2);
    declare v_total_ordenes int;
    declare v_ticket_promedio decimal(10,2);
    declare v_nuevos_usuarios int;
    
    set v_mes_pasado = date_format(date_sub(current_date(), interval 1 month), '%Y-%m');
    
    -- 1. calculo de métricas de ventas financieras
    select 
        coalesce(sum(dv.cantidad * dv.precio_unitario_congelado), 0),
        count(distinct v.id_venta)
    into v_total_dinero, v_total_ordenes
    from ventas v
    join detalle_ventas dv on v.id_venta = dv.id_venta
    where date_format(v.fecha_venta, '%Y-%m') = v_mes_pasado
      and v.estado not in ('cancelado');
      
    -- 2. calculo del ticket promedio (evitando división por cero)
    if v_total_ordenes > 0 then
        set v_ticket_promedio = v_total_dinero / v_total_ordenes;
    else
        set v_ticket_promedio = 0.00;
    end if;
    
    -- 3. calculo del crecimiento del numero de clientes
    select count(*) into v_nuevos_usuarios
    from clientes
    where date_format(fecha_registro, '%Y-%m') = v_mes_pasado;
    
    -- 4. guardado en logs
    insert into kpis_mensuales (mes_evaluado, total_facturado, cantidad_ordenes, ticket_promedio, clientes_nuevos)
    values (v_mes_pasado, v_total_dinero, v_total_ordenes, v_ticket_promedio, v_nuevos_usuarios);
    
    -- 5. registro del calculo
    insert into logs (message, id_cat_logs)
    values (
        concat('reporte mensual generado: calculados exitosamente los kpis para el periodo estadístico [', v_mes_pasado, ']'),
        1
    );
end //

delimiter ;


-- 16.

drop event if exists evt_refresh_materialized_views_nightly;

delimiter //

create event evt_refresh_materialized_views_nightly
on schedule every 1 day
starts date_add(concat(current_date(), ' 02:00:00'), interval 1 day)
do
begin
    truncate table vm_ventas_por_categoria;
    
    insert into vm_ventas_por_categoria (id_categoria, nombre_categoria, total_ventas_acumuladas, ultima_actualizacion)
    select 
        c.id_categoria,
        c.nombre,
        coalesce(sum(dv.cantidad * dv.precio_unitario_congelado), 0) as total_acumulado,
        now()
    from categorias c
    left join productos p on c.id_categoria = p.id_categoria
    left join detalle_ventas dv on p.id_producto = dv.id_producto
    left join ventas v on dv.id_venta = v.id_venta and v.estado not in ('cancelado')
    group by c.id_categoria, c.nombre;
    
    insert into logs (message, id_cat_logs)
    values ('mantenimiento nocturno: vista materializada [vm_ventas_por_categoria] actualizada con éxito', 1);
end //

delimiter ;

-- 17.
drop event if exists evt_log_database_size_weekly;

delimiter //

create event evt_log_database_size_weekly
on schedule every 1 week
starts current_timestamp
do
begin
    declare v_tamano_mb decimal(10,2);
    
    select 
        coalesce(sum(data_length + index_length) / 1024 / 1024, 0) into v_tamano_mb
    from information_schema.tables
    where table_schema = 'ecommerce_proyecto';
    
    insert into historial_tamano_db (esquema_nombre, tamano_megabytes)
    values ('ecommerce_proyecto', v_tamano_mb);
    
    insert into logs (message, id_cat_logs)
    values (concat('monitoreo de espacio: la base de datos ocupa actualmente ', v_tamano_mb, ' mb en el disco'), 1);
end //

delimiter ;


-- 18.
drop event if exists evt_detect_fraudulent_activity_hourly;

delimiter //

create event evt_detect_fraudulent_activity_hourly
on schedule every 1 hour
do
begin
    insert into logs (message, id_cat_logs)
    select 
        concat('alerta de fraude: el cliente id [', id_cliente, '] presenta comportamiento sospechoso con ', count(*), ' ventas canceladas en la última hora.'),
        5
    from ventas
    where estado = 'cancelado'
      and fecha_venta >= date_sub(current_timestamp(), interval 1 hour)
    group by id_cliente
    having count(*) > 3;
end //

delimiter ;

-- 19.
drop event if exists evt_generate_supplier_performance_report_monthly;

delimiter //

create event evt_generate_supplier_performance_report_monthly
on schedule every 1 month
starts date_add(last_day(current_date()), interval 1 day)
do
begin
    insert into logs (message, id_cat_logs)
    select 
        concat('reporte proveedor: "', prov.nombre, '" generó un volumen de ventas de $', 
               sum(dv.cantidad * dv.precio_unitario_congelado), ' durante el mes pasado.') as reporte,
        1
    from proveedores prov
    join productos prod on prov.id_proveedor = prod.id_proveedor
    join detalle_ventas dv on prod.id_producto = dv.id_producto
    join ventas v on dv.id_venta = v.id_venta
    where v.estado = 'entregado'
      and v.fecha_venta >= date_sub(current_date(), interval 1 month)
    group by prov.id_proveedor, prov.nombre;
end //

delimiter ;
-- 20.
drop event if exists evt_purge_soft_deleted_records_weekly;

delimiter //

create event evt_purge_soft_deleted_records_weekly
on schedule every 1 week
do
begin
	declare logs_purgados int default 0;
	
	select count(*) into logs_purgados
	from logs
	where fecha_log <= date_sub(current_date(), interval 30 day)
	  and id_cat_logs = 3;
	  
	if logs_purgados > 0 then
	    delete from logs
	    where fecha_log <= date_sub(current_date(), interval 30 day)
	      and id_cat_logs = 3;
	      
	    insert into logs (message, id_cat_logs)
	    values (
	        concat('mantenimiento de sistema: se han purgado físicamente ', logs_purgados, ' registros de logs antiguos (+30 días) para liberar espacio'), 
	        1
	    );
	end if;
end //

delimiter ;