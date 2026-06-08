use ecommerce_proyecto;

-- DANA
-- Creación de Roles Corporativos
CREATE ROLE IF NOT EXISTS Administrador_Sistema;
CREATE ROLE IF NOT EXISTS Gerente_Marketing;
CREATE ROLE IF NOT EXISTS Analista_Datos;
CREATE ROLE IF NOT EXISTS Empleado_Inventario;
CREATE ROLE IF NOT EXISTS Atencion_Cliente;
CREATE ROLE IF NOT EXISTS Auditor_Financiero;
CREATE ROLE IF NOT EXISTS Visitante;

-- Asignación Estratégica de Permisos
GRANT ALL PRIVILEGES ON ecommerce_db.* TO Administrador_Sistema;
GRANT SELECT ON ecommerce_db.ventas TO Gerente_Marketing;
GRANT SELECT ON ecommerce_db.clientes TO Gerente_Marketing;
GRANT SELECT ON ecommerce_db.* TO Analista_Datos;
GRANT SELECT, INSERT, UPDATE ON ecommerce_db.productos TO Empleado_Inventario;
REVOKE UPDATE (precio) ON ecommerce_db.productos FROM Empleado_Inventario;
GRANT SELECT ON ecommerce_db.productos TO Visitante;



-- SANTIAGO
-- 11.

revoke insert, update, delete, drop on *.* from 'analista_datos';

grant select on ecommerce_proyecto.* to 'analista_datos';
revoke select on ecommerce_proyecto.logs from 'analista_datos';


-- 12. 

grant execute on database ecommerce_proyecto to 'gerente_marketing';

-- 13. 
drop view if exists v_info_clientes_basica;

create view v_info_clientes_basica as
select 
    id_cliente,
    nombre,
    apellido,
    email,
    id_municipio,
    fecha_registro
from clientes;

revoke select, insert, update, delete on clientes from 'atencion_cliente';

grant select on v_info_clientes_basica to 'atencion_cliente';

grant select on ventas to 'atencion_cliente';

-- 14.

revoke update (precio) on productos from 'empleado_inventario';

grant select on productos to 'empleado_inventario';
grant update (stock, descripcion) on productos to 'empleado_inventario';


-- 15.
alter table clientes drop constraint if exists chk_contrasenia_segura;

alter table clientes add constraint chk_contrasenia_segura check (
    length(contrasenia) >= 12                  
    and contrasenia regexp '[a-z]'             
    and contrasenia regexp '[a-z]'             
    and contrasenia regexp '[0-9]'             
    and contrasenia regexp '[^a-za-z0-9]'
);
    
    
use ecommerce_proyecto;

-- 16.
drop user if exists 'root'@'%';


-- 17. crear rol visitante con acceso exclusivo a productos
drop role if exists 'visitante';
create role 'visitante';
grant select on ecommerce_proyecto.productos to 'visitante';


-- 18. limitar consultas por hora para analista_datos (vía usuario ejemplo)
create user if not exists 'analista_user'@'%' identified by 'analista_secure_password123!';
grant 'analista_datos' to 'analista_user'@'%';
alter user 'analista_user'@'%' with max_queries_per_hour 500;


-- 19. restringir ventas por sucursal (estructura y vista dinámica)
drop view if exists v_ventas_por_sucursal;
create view v_ventas_por_sucursal as
select v.* from ventas v
join asignacion_empleados_sucursal aes on v.id_sucursal = aes.id_sucursal
where aes.usuario_db = substring_index(current_user(), '@', 1);


-- 20. auditar intentos de inicio de sesión fallidos
set global log_error_verbosity = 3;
set global connection_control_min_connection_delay = 1000;


create table if not exists auditoria_accesos_fallidos (
    id_auditoria int auto_increment primary key,
    usuario_intentado varchar(100),
    host_origen varchar(100),
    fecha_intento timestamp default current_timestamp(),
    detalles text
);
