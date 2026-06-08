USE ecommerce_proyecto;


-- DANA
-- 1. Calcular el total en la venta
DROP FUNCTION IF EXISTS fn_CalcularTotalVenta;
DELIMITER //
CREATE FUNCTION fn_CalcularTotalVenta(p_id_venta INT) RETURNS DECIMAL(12,2) DETERMINISTIC
BEGIN
    DECLARE v_total DECIMAL(12,2);
    SELECT SUM(cantidad * precio_unitario_congelado) INTO v_total FROM detalle_ventas WHERE id_venta = p_id_venta;
    RETURN IFNULL(v_total, 0.00);
END //
DELIMITER ;

-- 2. Verificar la disponibilidad en el Stock
DROP FUNCTION IF EXISTS fn_VerificarDisponibilidadStock;
DELIMITER //
CREATE FUNCTION fn_VerificarDisponibilidadStock(p_id_prod INT, p_cant INT) RETURNS BOOLEAN DETERMINISTIC
BEGIN
    DECLARE v_stock INT;
    SELECT stock INTO v_stock FROM productos WHERE id_producto = p_id_prod;
    RETURN IF(v_stock >= p_cant, TRUE, FALSE);
END //
DELIMITER ;

-- 3. Obtener el precio del producto
DROP FUNCTION IF EXISTS fn_ObtenerPrecioProducto;
DELIMITER //
CREATE FUNCTION fn_ObtenerPrecioProducto(p_id_prod INT) RETURNS DECIMAL(10,2) DETERMINISTIC
BEGIN
    DECLARE v_precio DECIMAL(10,2);
    SELECT precio INTO v_precio FROM productos WHERE id_producto = p_id_prod;
    RETURN IFNULL(v_precio, 0.00);
END //
DELIMITER ;

-- 4. Calcular la antigüedad del cliente en meses (Corregida por falta de 'fecha_nacimiento')
DROP FUNCTION IF EXISTS fn_CalcularAntiguedadMeses;
DELIMITER //
CREATE FUNCTION fn_CalcularAntiguedadMeses(p_id_cliente INT) RETURNS INT DETERMINISTIC
BEGIN
    DECLARE v_meses INT;
    SELECT TIMESTAMPDIFF(MONTH, fecha_registro, NOW()) INTO v_meses FROM clientes WHERE id_cliente = p_id_cliente;
    RETURN IFNULL(v_meses, 0);
END //
DELIMITER ;

-- 5. Formatear el nombre completo
DROP FUNCTION IF EXISTS fn_FormatearNombreCompleto;
DELIMITER //
CREATE FUNCTION fn_FormatearNombreCompleto(p_nom VARCHAR(100), p_ape VARCHAR(100)) RETURNS VARCHAR(205) DETERMINISTIC
BEGIN
    RETURN CONCAT(p_ape, ', ', p_nom);
END //
DELIMITER ;

-- 6. Determinar si es cliente nuevo
DROP FUNCTION IF EXISTS fn_EsClienteNuevo;
DELIMITER //
CREATE FUNCTION fn_EsClienteNuevo(p_id_cliente INT) RETURNS BOOLEAN DETERMINISTIC
BEGIN
    DECLARE v_reg TIMESTAMP;
    SELECT fecha_registro INTO v_reg FROM clientes WHERE id_cliente = p_id_cliente;
    RETURN IF(DATEDIFF(NOW(), v_reg) <= 30, TRUE, FALSE);
END //
DELIMITER ;

-- 7. Calcular los costo de envio
DROP FUNCTION IF EXISTS fn_CalcularCostoEnvio;
DELIMITER //
CREATE FUNCTION fn_CalcularCostoEnvio(p_id_venta INT) RETURNS DECIMAL(10,2) DETERMINISTIC
BEGIN
    DECLARE v_items INT;
    SELECT SUM(cantidad) INTO v_items FROM detalle_ventas WHERE id_venta = p_id_venta;
    RETURN IF(v_items > 5, 0.00, 15.00);
END //
DELIMITER ;

-- 8. Aplicar el descuento
DROP FUNCTION IF EXISTS fn_AplicarDescuento;
DELIMITER //
CREATE FUNCTION fn_AplicarDescuento(p_monto DECIMAL(10,2), p_porcentaje DECIMAL(5,2)) RETURNS DECIMAL(10,2) DETERMINISTIC
BEGIN
    RETURN p_monto - (p_monto * (p_porcentaje / 100));
END //
DELIMITER ;

-- 9. Obtener la ultima fecha de compra
DROP FUNCTION IF EXISTS fn_ObtenerUltimaFechaCompra;
DELIMITER //
CREATE FUNCTION fn_ObtenerUltimaFechaCompra(p_id_cliente INT) RETURNS TIMESTAMP DETERMINISTIC
BEGIN
    DECLARE v_fecha TIMESTAMP;
    SELECT MAX(fecha_venta) INTO v_fecha FROM ventas WHERE id_cliente = p_id_cliente;
    RETURN v_fecha;
END //
DELIMITER ;

-- 10. Validar por formato Email (Optimizado con expresiones regulares reales)
DROP FUNCTION IF EXISTS fn_ValidarFormatoEmail;
DELIMITER //
CREATE FUNCTION fn_ValidarFormatoEmail(p_email VARCHAR(150)) RETURNS BOOLEAN DETERMINISTIC
BEGIN
    -- Comprueba que tenga caracteres antes del @, un dominio y una extensión de mínimo 2 letras
    RETURN IF(p_email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$', TRUE, FALSE);
END //
DELIMITER ;


-- SANTIAGO
-- 11.

drop function if exists fn_ObtenerNombreCategoria
delimiter //
create function fn_ObtenerNombreCategoria(fn_p_id_producto int)
returns varchar(150)
reads sql data 
begin
	declare categoria varchar(150);
	select c.nombre into categoria from productos p join categorias c on p.id_categoria = c.id_categoria where p.id_producto = fn_p_id_producto; 
	return categoria;
end //
delimiter ;

select fn_ObtenerNombreCategoria(12) as Categoria;


-- 12.
drop function if exists fn_ContarVentasCliente
create function fn_ContarVentasCliente(fn_c_id_cliente int)
returns int
reads sql data
begin
	declare veces_vendidas int;
	select
		count(c.id_cliente) into veces_vendidas
	from ventas v
	join clientes c on v.id_cliente = c.id_cliente
	where v.id_cliente = fn_c_id_cliente and v.estado != 'Cancelado';
	return veces_vendidas; 
end;
select fn_ContarVentasCliente(1) as veces_vendidas;

-- 13.
drop function if exists fn_CalcularDiasDesdeUltimaCompra
create function fn_CalcularDiasDesdeUltimaCompra(fn_c_id_cliente int)
returns int
reads sql data
begin
	declare ultima_compra int;
	select
	    round(avg(abs(datediff(fecha_venta, fecha_anterior))), 1) into ultima_compra
	from (
	    select 
	        id_cliente,
	        fecha_venta,
	        lag(fecha_venta) over(partition by id_cliente order by fecha_venta) as fecha_anterior
	    from ventas
	    where estado != 'cancelado'
	) ventas_secuenciales
	where fecha_anterior is not null and ventas_secuenciales.id_cliente = fn_c_id_cliente
	group by id_cliente;
	return ultima_compra;
end;
select fn_CalcularDiasDesdeUltimaCompra(1);

-- 14.
drop function if exists fn_DeterminarEstadoLealtad;
create function fn_DeterminarEstadoLealtad(fn_c_id_cliente int)
returns varchar(20)
reads sql data
begin
	declare lealtad varchar(20);
	declare cant_gastada decimal(10,2);
	select
		sum(dv.cantidad * dv.precio_unitario_congelado) into cant_gastada
	from ventas v
	join detalle_ventas dv on v.id_venta = dv.id_venta
	join clientes c on v.id_cliente = c.id_cliente
	where v.id_cliente = fn_c_id_cliente and v.estado != 'Cancelado';
	set lealtad = case
		when cant_gastada > 200000 then 'Oro'
		when cant_gastada > 150000 then 'Plata'
		when cant_gastada > 50000 then 'Bronce'
		else 'No Aplica'
	end;
	return lealtad;
end;
select fn_DeterminarEstadoLealtad(3) as lealtad;

-- 15.
drop function if exists fn_GenerarSKU;
create function fn_GenerarSKU(fn_p_id_producto int)
returns varchar(15)
reads sql data
begin
	declare sku char(8);
	select 
		concat(c.identificador_sku , '-', lpad(p.id_producto, 3, '0')) into sku
	from productos p
	left join categorias c on p.id_categoria = c.id_categoria
	where p.id_producto = fn_p_id_producto;
	return sku;
end;
select fn_GenerarSKU(1);

-- 16.
drop function if exists fn_CalcularIVA;
create function fn_CalcularIVA(fn_v_id_venta int)
returns decimal(10, 2)
reads sql data
begin
	declare IVA decimal(10, 2);
	declare subtotal decimal(10, 2);
	select 
		sum(dv.cantidad * dv.precio_unitario_congelado) into subtotal
	from ventas v
	left join detalle_ventas dv  on v.id_venta = dv.id_venta 
	where v.id_venta  = fn_v_id_venta;
	set IVA = subtotal * 0.19;
	return IVA;
end;
select fn_CalcularIVA(1);

-- 17.
drop function if exists fn_ObtenerStockTotalPorCategoria;
create function fn_ObtenerStockTotalPorCategoria(fn_ct_id_categoria int)
returns int
reads sql data
begin
	declare stock int;
	select 
		coalesce(sum(p.stock), 0) into stock
	from productos p 
	where p.id_categoria = fn_ct_id_categoria;
	return stock;
end;
select fn_ObtenerStockTotalPorCategoria(2);

-- 18.
drop function if exists fn_EstimarFechaEntrega;
create function fn_EstimarFechaEntrega(fn_c_id_municipio int)
returns varchar(50)
reads sql data
begin
	declare aproximado varchar(50);
	set aproximado = case 
			when fn_c_id_municipio % 5 = 0 then '1 Dia'
			when fn_c_id_municipio % 5 = 1 then '2 Dias'
			when fn_c_id_municipio % 5 = 2 then '3 Dias'
			when fn_c_id_municipio % 5 = 3 then '4 Dias'
			else '5 Dias'
		end;
	return aproximado; 
end;
select fn_EstimarFechaEntrega(5);

-- 19.
drop function if exists fn_ConvertirMoneda;
create function fn_ConvertirMoneda(fn_monto_convertir int)
returns decimal(10, 2)
reads sql data
begin
	declare cambio decimal(10, 2);
	declare moneda enum('EUR', 'USD', 'COP');
	declare tasa_cambio decimal(10, 8);
	
	set moneda = 'EUR';
	set tasa_cambio = case
			when moneda = 'EUR' then 0.000241
			when moneda = 'USD' then 0.000276
		end;
	set cambio = fn_monto_convertir * tasa_cambio;
	return cambio; 
end;
select fn_ConvertirMoneda(120000);

-- 20.
drop function if exists fn_ValidarComplejidadContrasena;
delimiter //
create function fn_ValidarComplejidadContrasena(fn_password varchar(255))
returns boolean
deterministic
no sql
begin
	declare v_es_segura boolean;
    set v_es_segura = case 
		when fn_password regexp '^(?=.*[0-9])(?=.*[!@#$%^&*(),.?":{}|<>_+\\-=\\[\\]\\\\\\/]).{10,}$' then 1
		else 0
	end;

	return v_es_segura;
end //
delimiter ;

select fn_ValidarComplejidadContrasena(c.contrasenia) from clientes c;