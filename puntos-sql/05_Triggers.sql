USE ecommerce_proyecto;

-- =========================================================================
-- Trigger 1: Guardar cambios históricos de precios (Centralizado en logs)
-- =========================================================================
DROP TRIGGER IF EXISTS trg_audit_precio_producto_after_update;
DELIMITER //
CREATE TRIGGER trg_audit_precio_producto_after_update 
AFTER UPDATE ON productos 
FOR EACH ROW 
BEGIN
    IF OLD.precio <> NEW.precio THEN 
        INSERT INTO logs(message, id_cat_logs) 
        VALUES (
            CONCAT('Auditoría Precio - Producto: ', NEW.nombre, ' (ID: ', NEW.id_producto, ') cambió de $', OLD.precio, ' a $', NEW.precio),
            1 -- Categoría: promociones / descuentos
        ); 
    END IF;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 2: Comprobar disponibilidad de stock antes de insertar detalle
-- =========================================================================
DROP TRIGGER IF EXISTS trg_check_stock_before_insert_venta;
DELIMITER //
CREATE TRIGGER trg_check_stock_before_insert_venta 
BEFORE INSERT ON detalle_ventas 
FOR EACH ROW 
BEGIN
    DECLARE v_stock INT;
    SELECT stock INTO v_stock FROM productos WHERE id_producto = NEW.id_producto;
    IF v_stock < NEW.cantidad THEN 
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Stock Insuficiente'; 
    END IF;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 3: Descontar stock automáticamente tras registrar ítem comprado
-- =========================================================================
DROP TRIGGER IF EXISTS trg_update_stock_after_insert_venta;
DELIMITER //
CREATE TRIGGER trg_update_stock_after_insert_venta 
AFTER INSERT ON detalle_ventas 
FOR EACH ROW 
BEGIN
    UPDATE productos SET stock = stock - NEW.cantidad WHERE id_producto = NEW.id_producto;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 4: Impedir eliminar categoría con productos vinculados
-- =========================================================================
DROP TRIGGER IF EXISTS trg_prevent_delete_categoria_with_products;
DELIMITER //
CREATE TRIGGER trg_prevent_delete_categoria_with_products 
BEFORE DELETE ON categorias 
FOR EACH ROW 
BEGIN
    DECLARE v_cant INT;
    SELECT COUNT(*) INTO v_cant FROM productos WHERE id_categoria = OLD.id_categoria;
    IF v_cant > 0 THEN 
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Denegado: Categoría con productos activos'; 
    END IF;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 5: Log automático de nuevos usuarios (Centralizado en logs)
-- =========================================================================
DROP TRIGGER IF EXISTS trg_log_new_customer_after_insert;
DELIMITER //
CREATE TRIGGER trg_log_new_customer_after_insert 
AFTER INSERT ON clientes 
FOR EACH ROW 
BEGIN
    INSERT INTO logs(message, id_cat_logs) 
    VALUES (
        CONCAT('Nuevo usuario registrado: ', NEW.nombre, ' ', NEW.apellido, ' (Email: ', NEW.email, ')'), 
        6 -- Categoría: clientes | alertas
    );
END //
DELIMITER ;

-- =========================================================================
-- Trigger 6: Notificar facturación al confirmarse entrega (Centralizado en logs)
-- Modificado: Ya no usa columnas inexistentes, calcula el total al vuelo
-- =========================================================================
DROP TRIGGER IF EXISTS trg_update_total_gastado_cliente;
DELIMITER //
CREATE TRIGGER trg_update_total_gastado_cliente 
AFTER UPDATE ON ventas 
FOR EACH ROW 
BEGIN
    DECLARE v_total_venta DECIMAL(10,2);
    
    -- Evaluamos el cambio de estado usando el ENUM original ('entregado')
    IF NEW.estado = 'entregado' AND OLD.estado <> 'entregado' THEN
        -- Calculamos dinámicamente el monto desde los detalles
        SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00) 
        INTO v_total_venta 
        FROM detalle_ventas 
        WHERE id_venta = NEW.id_venta;
        
        INSERT INTO logs(message, id_cat_logs)
        VALUES (
            CONCAT('Venta Entregada exitosamente. ID Venta: ', NEW.id_venta, ' | Cliente ID: ', NEW.id_cliente, ' | Monto Total: $', v_total_venta),
            2 -- Categoría: ventas | actualizaciones
        );
    END IF;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 8: Impedir que stock sea actualizado a valores negativos de forma manual
-- =========================================================================
DROP TRIGGER IF EXISTS trg_prevent_negative_stock;
DELIMITER //
CREATE TRIGGER trg_prevent_negative_stock 
BEFORE UPDATE ON productos 
FOR EACH ROW 
BEGIN
    IF NEW.stock < 0 THEN 
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El inventario final no puede ser negativo'; 
    END IF;
END //
DELIMITER ;

-- =========================================================================
-- Trigger 9: Capitalizar primera letra de nombres y apellidos automáticamente
-- =========================================================================
DROP TRIGGER IF EXISTS trg_capitalize_nombre_cliente;
DELIMITER //
CREATE TRIGGER trg_capitalize_nombre_cliente 
BEFORE INSERT ON clientes 
FOR EACH ROW 
BEGIN
    SET NEW.nombre = CONCAT(UPPER(SUBSTRING(NEW.nombre,1,1)), LOWER(SUBSTRING(NEW.nombre,2)));
    SET NEW.apellido = CONCAT(UPPER(SUBSTRING(NEW.apellido,1,1)), LOWER(SUBSTRING(NEW.apellido,2)));
END //
DELIMITER ;

-- =========================================================================
-- Trigger 10: Registrar actualización de montos en bitácora (Centralizado en logs)
-- Modificado: Ya no altera 'ventas.total', genera una alerta del cambio de ticket
-- =========================================================================
DROP TRIGGER IF EXISTS trg_recalculate_total_venta_on_detalle_change;
DELIMITER //
CREATE TRIGGER trg_recalculate_total_venta_on_detalle_change 
AFTER INSERT ON detalle_ventas 
FOR EACH ROW 
BEGIN
    DECLARE v_nuevo_total DECIMAL(10,2);
    
    SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00) 
    INTO v_nuevo_total 
    FROM detalle_ventas 
    WHERE id_venta = NEW.id_venta;

    INSERT INTO logs(message, id_cat_logs)
    VALUES (
        CONCAT('Detalle agregado a Venta ID: ', NEW.id_venta, '. Nuevo total calculado del ticket: $', v_nuevo_total),
        2 -- Categoría: ventas | actualizaciones
    );
END //
DELIMITER ;
-- 11.
drop trigger if exists trg_log_order_status_change;

delimiter //

create trigger trg_log_order_status_change
after update on ventas
for each row
begin
if old.estado <> new.estado then
insert into logs(message, id_cat_logs)
values(
concat(
'la venta con id ', new.id_venta,
' cambio su estado de "', old.estado,
'" a "', new.estado, '"'
),
2
);
end if;
end //

delimiter ;

-- 12.
drop trigger if exists trg_prevent_price_zero_or_less;

delimiter //

create trigger trg_prevent_price_zero_or_less
before insert on productos
for each row
begin
if new.precio <= 0 then
signal sqlstate '45000'
set message_text = 'Precio invalido por favor intentar nuevamente';
end if;
end //

delimiter ;

insert into productos (nombre, descripcion, precio, costo, stock, sku, visitas, id_categoria, id_proveedor)
values ('producto de prueba error', 'este producto debería ser bloqueado', 0.00, 0.00, 5, 'sku-002', 0, 1, 1);

-- 13.
drop trigger if exists trg_send_stock_alert_on_low_stock;

delimiter //

create trigger trg_send_stock_alert_on_low_stock
after update on productos
for each row
begin
if new.stock < 100 then
insert into logs(message, id_cat_logs) values
(concat('Se ha detectado que el producto "', new.nombre,
'" se encuentra bajo en unidades'), 3);
end if;
end //

delimiter ;

-- 14.
drop trigger if exists trg_archive_deleted_venta;

delimiter //

create trigger trg_archive_deleted_venta
before delete on ventas
for each row
begin
declare subtotal decimal(10, 2);
select coalesce(sum(dv.cantidad * dv.precio_unitario_congelado), 0) into subtotal
from detalle_ventas dv
where dv.id_venta = old.id_venta;

insert into logs(message, id_cat_logs) 
	values(
		concat(
        'alerta de sistema: se ha eliminado la venta con id [', old.id_venta, 
        '] perteneciente al cliente id [', old.id_cliente, 
        ']. el monto total de la venta era de $', subtotal),
        1
    );
end //

delimiter ;

delete from ventas
where id_venta = 10;

-- 15.
drop trigger if exists trg_validate_email_format_on_customer;

delimiter //

create trigger trg_validate_email_format_on_customer
before insert on clientes
for each row
begin
if new.email not regexp '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+.[a-zA-Z]{2,}$' then
signal sqlstate '45000'
set message_text = 'error: el formato del correo electrónico proporcionado no es válido';
end if;
end //

delimiter ;

insert into clientes (nombre, apellido, email, id_municipio, contrasenia)
values ('santiago', 'dominguez', 'correo_invalido.com', 3, 'contrasena123!');
insert into clientes (nombre, apellido, email,id_municipio, contrasenia)
values ('santiago', 'dominguez', 'santiago.dev@gmail.com', 3, 'contrasena123!');

-- 17.
create table referidos (
id_referencia int auto_increment primary key,
id_referente int not null,
id_referido int not null unique,
fecha_referencia timestamp default current_timestamp(),
foreign key (id_referente) references clientes(id_cliente),
foreign key (id_referido) references clientes(id_cliente)
);

drop trigger if exists trg_prevent_self_referral;

delimiter //

create trigger trg_prevent_self_referral
before insert on referidos
for each row
begin
if new.id_referente = new.id_referido then
signal sqlstate '45000'
set message_text = 'operación denegada: un cliente no puede referenciarse a sí mismo';
end if;
end //

delimiter ;

-- 18.
drop trigger if exists trg_log_permission_changes;

delimiter //

create trigger trg_log_permission_changes
before update on clientes
for each row
begin
signal sqlstate '45000'
set message_text = 'error: las columnas de privilegios especificadas no existen en la tabla clientes';
end //

delimiter ;

-- 19.
drop trigger if exists trg_assign_default_category_on_null;

delimiter //

create trigger trg_assign_default_category_on_null
before insert on productos
for each row
begin
if new.id_categoria is null then
set new.id_categoria = 1;
end if;
end //

delimiter ;

insert into productos(nombre, precio, costo, stock, visitas, sku, activo, id_categoria, id_proveedor)
values(
concat('producto ', 14567),
12465,
12354.65,
floor(rand() * 1000),
floor(rand() * 200),
'null-123',
true,
null,
floor(1 + rand() * 50)
);

-- 20. de nuevo esto no deberia estar aqui debido a que se puede sacar de los datos en la db SIN EMBARGO asi se haria
/*
drop trigger if exists trg_count_insert_producto;

delimiter //

create trigger trg_count_insert_producto
after insert on productos
for each row
begin
    update categorias
    set total_productos = total_productos + 1
    where id_categoria = new.id_categoria;
end //

delimiter ;*/


-- esto solo cubre las inserciones para reduccion se debe hacer con update mirando y comprobando el stack si sube o baja ademas de que hay la posibilidad de que se cambie de categoria un producto por esta y ams razones NO lo voy a implementar
