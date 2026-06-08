use ecommerce_proyecto;


-- Procedimiento 1:
CREATE PROCEDURE sp_RealizarNuevaVenta(
    IN p_id_cli INT, 
    IN p_id_prod INT, 
    IN p_cant INT
)
BEGIN
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_id_v INT;
    
   
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;
        SELECT precio INTO v_precio FROM productos WHERE id_producto = p_id_prod;
        
       
        INSERT INTO ventas(id_cliente, estado) VALUES (p_id_cli, 'pago pendiente');
        
        INSERT INTO detalle_ventas(id_venta, id_producto, cantidad, precio_unitario_congelado) 
        VALUES (v_id_v, p_id_prod, p_cant, v_precio);
    COMMIT;
END;

-- Procedimiento 2: Agregar nuevo producto al inventario
DROP PROCEDURE IF EXISTS sp_ActualizarDireccionCliente;

DELIMITER //

CREATE PROCEDURE sp_ActualizarDireccionCliente(
    IN p_id_cli INT, 
    IN p_dir TEXT
)
BEGIN
    DECLARE v_municipio_id INT;

    SELECT m.id_municipio INTO v_municipio_id
    FROM municipios m
    WHERE m.nombre LIKE CONCAT('%', p_dir, '%') 
    LIMIT 1;

    IF v_municipio_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'error: no se encontró ningún municipio que coincida con la dirección proporcionada';
    ELSE
        UPDATE clientes 
        SET id_municipio = v_municipio_id 
        WHERE id_cliente = p_id_cli;
    END IF;
END //

DELIMITER ;

-- Procedimiento 5: Obtener historial consolidado de facturación
CREATE PROCEDURE sp_ObtenerHistorialComprasCliente(IN p_id_cli INT)
BEGIN
	SELECT 
		v.id_venta, 
		v.fecha_venta, 
		SUM(dv.cantidad * dv.precio_unitario_congelado) 
	FROM ventas v 
	JOIN detalle_ventas dv ON dv.id_venta = v.id_venta 
	WHERE v.id_cliente = p_id_cli 
	GROUP BY  dv.id_venta;
END;

-- SANTIAGO
-- 11.
drop procedure if exists sp_RegistrarNuevoCliente;

delimiter //

create procedure sp_RegistrarNuevoCliente(
    in p_nombre varchar(75),
    in p_apellido varchar(75),
    in p_email varchar(100),
    in p_contrasenia char(16),
    in p_id_municipio int
)
begin
    if exists (select 1 from clientes where email = p_email) then
        signal sqlstate '45000'
        set message_text = 'error: el correo electrónico ya se encuentra registrado en el sistema';
    else
        insert into clientes (nombre, apellido, email, contrasenia, id_municipio, fecha_registro)
        values (p_nombre, p_apellido, p_email, p_contrasenia, p_id_municipio, now());
    end if;
end //

delimiter ;

-- 12.
drop procedure if exists sp_ObtenerDetallesProductoCompleto;

delimiter //

create procedure sp_ObtenerDetallesProductoCompleto(
    in p_id_producto int
)
begin
    select 
        p.id_producto,
        p.nombre as producto_nombre,
        p.descripcion as producto_descripcion,
        p.precio,
        p.costo,
        p.stock,
        p.sku,
        p.activo,
        p.visitas,
        c.nombre as categoria_nombre,
        c.identificador_sku as categoria_prefijo,
        prov.nombre as proveedor_nombre,
        prov.email_contacto as proveedor_email
    from productos p
    join categorias c on p.id_categoria = c.id_categoria
    join proveedores prov on p.id_proveedor = prov.id_proveedor
    where p.id_producto = p_id_producto;
end //

delimiter ;

-- 13. drop procedure if exists sp_FusionarCuentasCliente;

delimiter //

create procedure sp_FusionarCuentasCliente(
    in p_id_cliente_viejo int,
    in p_id_cliente_nuevo int
)
begin
    declare exit handler for sqlexception
    begin
        rollback;
        signal sqlstate '45000' set message_text = 'error crítico: la fusión de cuentas ha fallado. transaccion revertida';
    end;

    start transaction;
        update ventas
        set id_cliente = p_id_cliente_nuevo
        where id_cliente = p_id_cliente_viejo;
        delete from clientes
        where id_cliente = p_id_cliente_viejo;
        insert into logs (message, id_cat_logs)
        values (concat('seguridad: se ha fusionado exitosamente la cuenta id [', p_id_cliente_viejo, '] dentro de la cuenta id [', p_id_cliente_nuevo, ']'), 1);
    commit;
end //

delimiter ;

-- 14.
drop procedure if exists sp_AsignarProductoAProveedor;

delimiter //

create procedure sp_AsignarProductoAProveedor(
    in p_id_producto int,
    in p_id_proveedor int
)
begin
    if not exists (select 1 from productos where id_producto = p_id_producto) then
        signal sqlstate '45000' set message_text = 'error: el producto especificado no existe';
    elseif not exists (select 1 from proveedores where id_proveedor = p_id_proveedor) then
        signal sqlstate '45000' set message_text = 'error: el proveedor especificado no existe';
    else
        update productos
        set id_proveedor = p_id_proveedor
        where id_producto = p_id_producto;
    end if;
end //

delimiter ;

-- 15.
drop procedure if exists sp_BuscarProductos;

delimiter //

create procedure sp_BuscarProductos(
    in p_busqueda varchar(100),
    in p_id_categoria int,
    in p_precio_min decimal(10,2),
    in p_precio_max decimal(10,2)
)
begin
    select p.*, c.nombre as categoria_nombre
    from productos p
    join categorias c on p.id_categoria = c.id_categoria
    where p.activo = true
      and (p_busqueda is null or p_busqueda = '' or p.nombre like concat('%', p_busqueda, '%') or p.descripcion like concat('%', p_busqueda, '%'))
      and (p_id_categoria is null or p_id_categoria = 0 or p.id_categoria = p_id_categoria)
      and (p_precio_min is null or p.precio >= p_precio_min)
      and (p_precio_max is null or p.precio <= p_precio_max);
end //

delimiter ;

-- 16. 
drop procedure if exists sp_ObtenerDashboardAdmin;

delimiter //

create procedure sp_ObtenerDashboardAdmin()
begin
    declare v_ventas_hoy int;
    declare v_ingresos_hoy decimal(12,2);
    declare v_total_clientes int;
    
    select count(distinct v.id_venta), coalesce(sum(dv.cantidad * dv.precio_unitario_congelado), 0.00)
    into v_ventas_hoy, v_ingresos_hoy
    from ventas v
    left join detalle_ventas dv on v.id_venta = dv.id_venta
    where date(v.fecha_venta) = current_date()
      and v.estado not in ('cancelado');
      
    select count(*) into v_total_clientes from clientes;
    
    select 
        v_ventas_hoy as ordenes_del_dia,
        v_ingresos_hoy as facturacion_del_dia,
        v_total_clientes as usuarios_totales_sistema,
        current_timestamp() as fecha_corte_dashboard;
end //

delimiter ;

-- 17. 
drop procedure if exists sp_ProcesarPago;

delimiter //

create procedure sp_ProcesarPago(
    in p_id_venta int
)
begin
    if not exists (select 1 from ventas where id_venta = p_id_venta) then
        signal sqlstate '45000' set message_text = 'error: la orden de venta especificada no existe';
    else
        update ventas
        set estado = 'procesando'
        where id_venta = p_id_venta;
        
        insert into logs (message, id_cat_logs)
        values (concat('pasarela pagos: transaccion autorizada. la venta id [', p_id_venta, '] cambio su estado a procesando'), 1);
    end if;
end //

delimiter ;

-- 18. 
-- tabla de soporte para almacenar las reseñas :/
create table if not exists resenias_productos (
    id_resenia int auto_increment primary key,
    id_cliente int not null,
    id_producto int not null,
    calificacion int not null check (calificacion between 1 and 5),
    comentario text,
    fecha_resenia timestamp default current_timestamp(),
    foreign key (id_cliente) references clientes(id_cliente),
    foreign key (id_producto) references productos(id_producto)
);

drop procedure if exists sp_AnadirReseniaProducto;

delimiter //

create procedure sp_AnadirReseniaProducto(
    in p_id_cliente int,
    in p_id_producto int,
    in p_calificacion int,
    in p_comentario text
)
begin
    if not exists (
        select 1 
        from ventas v
        join detalle_ventas dv on v.id_venta = dv.id_venta
        where v.id_cliente = p_id_cliente and dv.id_producto = p_id_producto and v.estado = 'entregado'
    ) then
        signal sqlstate '45000' 
        set message_text = 'denegado: no puedes dejar una reseña de un producto que no has comprado o que no te ha sido entregado';
    else
        insert into resenias_productos (id_cliente, id_producto, calificacion, comentario)
        values (p_id_cliente, p_id_producto, p_calificacion, p_comentario);
    end if;
end //

delimiter ;

-- 19.
drop procedure if exists sp_ObtenerProductosRelacionados;

delimiter //

create procedure sp_ObtenerProductosRelacionados(
    in p_id_producto int
)
begin
    select 
        prod.id_producto,
        prod.nombre,
        prod.precio,
        count(*) as veces_comprado_juntos
    from detalle_ventas dv_coincidentes
    join detalle_ventas dv_otros on dv_coincidentes.id_venta = dv_otros.id_venta
    join productos prod on dv_otros.id_producto = prod.id_producto
    where dv_coincidentes.id_producto = p_id_producto
      and dv_otros.id_producto <> p_id_producto
    group by prod.id_producto, prod.nombre, prod.precio
    order by veces_comprado_juntos desc
    limit 5;
end //

delimiter ;

-- 20.
drop procedure if exists sp_MoverProductosEntreCategorias;

delimiter //

create procedure sp_MoverProductosEntreCategorias(
    in p_id_categoria_origen int,
    in p_id_categoria_destino int
)
begin
    declare v_cantidad_movidos int;

    if not exists (select 1 from categorias where id_categoria = p_id_categoria_destino) then
        signal sqlstate '45000' set message_text = 'error: la categoría destino no existe en el catálogo';
    else
        select count(*) into v_cantidad_movidos 
        from productos 
        where id_categoria = p_id_categoria_origen;
        
        update productos
        set id_categoria = p_id_categoria_destino
        where id_categoria = p_id_categoria_origen;

        insert into logs (message, id_cat_logs)
        values (concat('inventario: se han trasladado de forma masiva [', v_cantidad_movidos, '] productos desde la categoría id [', p_id_categoria_origen, '] hacia la categoría id [', p_id_categoria_destino, ']'), 1);
    end if;
end //

delimiter ;