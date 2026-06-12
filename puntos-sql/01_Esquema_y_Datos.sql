drop database if exists ecommerce_proyecto;
create database ecommerce_proyecto;
use ecommerce_proyecto;

create table municipios(
	id_municipio int auto_increment primary key,
	nombre varchar(100) unique not null
);

create table categorias(
	id_categoria int auto_increment primary key,
	nombre varchar(100) not null unique,
	descripcion varchar(350),
	identificador_sku char(4) not null unique 
);

create table proveedores(
	id_proveedor int auto_increment primary key,
	nombre varchar(150) not null unique,
	email_contacto varchar(150) unique,
	telefono_contacto varchar(15) unique
);

create table promociones (
    id_promocion int auto_increment primary key,
    nombre_promocion varchar(150) not null unique,
    porcentaje_descuento decimal(5,2) not null check(porcentaje_descuento > 0 and porcentaje_descuento <= 100)
);

create table activaciones_promocion (
    id_activacion int auto_increment primary key,
    id_promocion int not null,
    id_categoria int not null,
    fecha_inicio timestamp not null,
    fecha_fin timestamp not null,
    foreign key (id_promocion) references promociones(id_promocion),
    foreign key (id_categoria) references categorias(id_categoria),
    constraint chk_fechas_activacion check (fecha_fin > fecha_inicio)
);

create table productos(
	id_producto int auto_increment primary key,
	nombre varchar(150) not null unique,
	descripcion varchar(350),
	precio decimal(10, 2) not null check(precio > 0),
	costo decimal(10, 2) not null,
	stock int not null check(stock >= 0) default 0,
	sku varchar(20) not null unique,
	fecha_creacion timestamp default current_timestamp(),
	activo bool default true,
	visitas int,
	id_categoria int not null,
	id_proveedor int not null,
	foreign key (id_categoria) references categorias(id_categoria),
	foreign key (id_proveedor) references proveedores(id_proveedor),
	constraint chk_costo_precio check (costo > 0 and costo < precio),
	constraint chk_vistas_producto check (visitas >= 0)
);

create table clientes(
	id_cliente int auto_increment primary key,
	nombre varchar(75) not null,
	apellido varchar(75) not null,
	email varchar(100) not null unique,
	contrasenia char(16) not null,
	id_municipio int not null,
 direccion_envio int not null,
	fecha_registro timestamp default current_timestamp(),
	foreign key (id_municipio) references municipios(id_municipio)
);

create table ventas(
	id_venta int auto_increment primary key,
	fecha_venta timestamp default current_timestamp(),
	estado enum('pago pendiente', 'procesando', 'enviado', 'entregado', 'cancelado') not null,
	id_cliente int not null,
	foreign key (id_cliente) references clientes(id_cliente)
);

create table detalle_ventas(
	id_detalle int auto_increment primary key,
	cantidad int not null check(cantidad > 0),
	precio_unitario_congelado decimal(10, 2) not null,
	id_producto int not null,
	id_venta int not null,
	foreign key (id_producto) references productos(id_producto),
	foreign key (id_venta) references ventas(id_venta)
);

create table categoria_logs(
	id_cat_logs int auto_increment primary key,
	nombre varchar(100)
); 

create table logs(
	id_log int auto_increment primary key,
	message text not null,
	fecha_log timestamp default current_timestamp(),
	id_cat_logs int not null,
	foreign key (id_cat_logs) references categoria_logs(id_cat_logs)
);


-- poblacion de datos

insert ignore into categoria_logs(nombre) values 
	('promociones / descuentos'),
	('ventas | actualizaciones'),
	('alertas'),
	('archivo'),
	('alertas | actualizacion roles'),
	('clientes | alertas')
;

insert into categorias(nombre, identificador_sku) values
	('electronicos', 'elec'),
	('belleza', 'bell'),
	('accesorios', 'acce'),
	('comida', 'comi'),
	('ropa', 'ropa');
	
drop procedure if exists poblar_proveedores;
delimiter //
create procedure poblar_proveedores()
begin
	declare i int default 1;
	start transaction;
	while i <= 50 do
		insert ignore into proveedores(nombre, email_contacto, telefono_contacto) 
		values(
			concat('proveedor ', i),
			concat(i, '@google.com'),
			concat('+52312-', 100 + i)
		);
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_proveedores;

drop procedure if exists poblar_productos;
delimiter //
create procedure poblar_productos()
begin
	declare i int default 1;
	declare precio_rand decimal(10,2);
	declare costo_rand decimal(10,2);
	start transaction;
	while i <= 100 do
		set costo_rand = round(10 + (rand() * 5000), 2);
		set precio_rand = round(costo_rand + 5 + (rand() * 2000), 2);
		
		insert ignore into productos(nombre, precio, costo, stock, visitas, sku, activo, id_categoria, id_proveedor) 
		values(
			concat('producto ', i),
			precio_rand,
			costo_rand,
			floor(rand() * 1000),
			floor(rand() * 200),
			concat(
				case 
					when i % 5 = 0 then 'elec'
					when i % 5 = 1 then 'bell'
					when i % 5 = 2 then 'acce'
					when i % 5 = 3 then 'comi'
					else 'ropa'
				end,
				'-', i
			),
			true,
			case 
				when i % 5 = 0 then 1
				when i % 5 = 1 then 2
				when i % 5 = 2 then 3
				when i % 5 = 3 then 4
				else 5
			end,
			floor(1 + rand() * 50)
		);
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_productos;

drop procedure if exists poblar_municipios;
delimiter //
create procedure poblar_municipios()
begin
	declare i int default 1;
	start transaction;
	while i <= 50 do
		insert ignore into municipios(nombre) 
		values(
			concat('municipio #', i)		
		);
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_municipios;

drop procedure if exists poblar_clientes;
delimiter //
create procedure poblar_clientes()
begin
	declare i int default 1;
	start transaction;
	while i <= 50 do
		insert ignore into clientes(nombre, apellido, email, contrasenia, id_municipio) 
		values(
			concat('nombre ', i),
			concat('apellido ', i),
			concat(i, '@c_gmail.com'),
			left(md5(rand()), 16),
			floor(1 + rand() * 50)
		);
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_clientes;

drop procedure if exists poblar_ventas;
delimiter //
create procedure poblar_ventas()
begin
	declare i int default 1;
	declare estado_rand varchar(20);
	start transaction;
	while i <= 50 do
		set estado_rand = case floor(1 + rand() * 5)
			when 1 then 'pago pendiente'
			when 2 then 'procesando'
			when 3 then 'enviado'
			when 4 then 'entregado'
			else 'cancelado'
		end;

		insert ignore into ventas(fecha_venta, estado, id_cliente) 
		values(
			date_add(
			    date_add('2023-01-01 00:00:00', interval floor(rand() * 1000) day),
			    interval floor(rand() * 86400) second
			),
			estado_rand,
			floor(1 + rand() * 50)
		);
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_ventas;

drop procedure if exists poblar_detalle;
delimiter //
create procedure poblar_detalle()
begin
	declare i int default 1;
	declare p decimal(10,2) default null;
	declare prod_id int;
	declare venta_id int;
	
	start transaction;
	while i <= 100 do
		set prod_id = floor(1 + rand() * 100);
		set p = null;
		
		select precio into p from productos where id_producto = prod_id;
		set venta_id = floor(1 + rand() * 50);
		
		if p is not null then
			insert ignore into detalle_ventas(cantidad, precio_unitario_congelado, id_producto, id_venta) 
			values(
				floor(1 + rand() * 10),
				p,
				prod_id,
				venta_id
			);
		end if;
		set i = i + 1;
	end while;
	commit;
end //
delimiter ;
call poblar_detalle;

insert into promociones (nombre_promocion, porcentaje_descuento) values 
('oferta relámpago', 15.00),
('gran liquidación', 30.00);

insert into activaciones_promocion (id_promocion, id_categoria, fecha_inicio, fecha_fin)
values (2, 5, '2024-03-01 00:00:00', '2026-03-07 23:59:59');

insert into activaciones_promocion (id_promocion, id_categoria, fecha_inicio, fecha_fin)
values (1, 5, '2024-04-15 00:00:00', '2024-04-22 23:59:59');

insert into activaciones_promocion (id_promocion, id_categoria, fecha_inicio, fecha_fin)
values (1, 1, '2024-06-01 00:00:00', '2024-06-07 23:59:59');