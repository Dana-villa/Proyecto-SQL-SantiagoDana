use ecommerce_proyecto;


-- DANA puntos 1 - 10
-- 1.
SELECT p.nombre, SUM(d.cantidad * d.precio_unitario_congelado) AS ingresos_totales
FROM detalle_ventas d 
JOIN productos p ON d.id_producto = p.id_producto
GROUP BY p.id_producto, p.nombre 
ORDER BY ingresos_totales DESC 
LIMIT 10;	

-- 2. 
SELECT p.nombre, IFNULL(SUM(d.cantidad), 0) AS unidades_vendidas
FROM productos p 
LEFT JOIN detalle_ventas d ON p.id_producto = d.id_producto
GROUP BY p.id_producto, p.nombre 
ORDER BY unidades_vendidas ASC 
LIMIT 2;

-- 3.
SELECT c.id_cliente, c.nombre, c.apellido, 
       SUM(dv.cantidad * dv.precio_unitario_congelado) AS total_gastado
FROM clientes c
JOIN ventas v ON c.id_cliente = v.id_cliente
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
WHERE v.estado != 'cancelado'
GROUP BY c.id_cliente, c.nombre, c.apellido
ORDER BY total_gastado DESC 
LIMIT 5;

-- 4.
SELECT YEAR(v.fecha_venta) AS anio, MONTH(v.fecha_venta) AS mes, 
       SUM(dv.cantidad * dv.precio_unitario_congelado) AS facturacion_mensual
FROM ventas v
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
WHERE v.estado != 'cancelado'
GROUP BY YEAR(v.fecha_venta), MONTH(v.fecha_venta) 
ORDER BY anio DESC, mes DESC;

-- 5.
SELECT YEAR(fecha_registro) AS anio, QUARTER(fecha_registro) AS trimestre, COUNT(*) AS nuevos_usuarios
FROM clientes 
GROUP BY YEAR(fecha_registro), QUARTER(fecha_registro);

-- 6. 
SELECT ROUND(
    (COUNT(DISTINCT t.id_cliente) / (SELECT COUNT(*) FROM clientes)) * 100, 2
) AS tasa_recompra_porcentaje
FROM (
    SELECT id_cliente 
    FROM ventas 
    GROUP BY id_cliente 
    HAVING COUNT(id_venta) > 1
) AS t;

-- 7.
SELECT p1.nombre AS producto_A, p2.nombre AS producto_B, COUNT(*) AS frecuencia_coincidencia
FROM detalle_ventas d1
JOIN detalle_ventas d2 ON d1.id_venta = d2.id_venta AND d1.id_producto < d2.id_producto
JOIN productos p1 ON d1.id_producto = p1.id_producto
JOIN productos p2 ON d2.id_producto = p2.id_producto
GROUP BY d1.id_producto, d2.id_producto, p1.nombre, p2.nombre 
ORDER BY frecuencia_coincidencia DESC;

-- 8. 
SELECT c.nombre AS categoria, ROUND(SUM(dv.cantidad) / (SUM(p.stock) + 1), 2) AS indice_rotacion
FROM categorias c
JOIN productos p ON c.id_categoria = p.id_categoria
LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
GROUP BY c.id_categoria, c.nombre;

-- 9.
SELECT nombre, stock FROM productos WHERE stock < 50 AND activo = TRUE;

-- 10.
SELECT CONCAT(c.nombre, ' ', c.apellido) AS cliente, c.email, v.id_venta, 
       SUM(dv.cantidad * dv.precio_unitario_congelado) AS total_pendiente, 
       v.fecha_venta
FROM ventas v 
JOIN clientes c ON v.id_cliente = c.id_cliente
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
WHERE v.estado = 'pago pendiente' AND v.fecha_venta < NOW() - INTERVAL 1 HOUR
GROUP BY v.id_venta, c.nombre, c.apellido, c.email, v.fecha_venta;

-- 11.
select
	pr.nombre as proveedor,
	concat('id: ',p.id_producto, ' | ',p.nombre) as producto,
	sum(dv.cantidad) as cantidad_comprada,
	sum(dv.precio_unitario_congelado * dv.cantidad) as total_ventas
from productos p 
join detalle_ventas dv on p.id_producto = dv.id_producto  
join proveedores pr on p.id_proveedor = pr.id_proveedor
group by p.id_producto , p.nombre
order by total_ventas desc;

-- 12.
select
	m.nombre  as municipio,
	sum(dv.precio_unitario_congelado  * dv.cantidad) as total_venta
from ventas v
join clientes c on v.id_cliente = c.id_cliente
join municipios m on m.id_municipio = c.id_municipio 
join detalle_ventas dv on v.id_venta = dv.id_venta
group by m.nombre
order by total_venta desc;

-- 13.
select
	count(hour(v.fecha_venta )) as veces_compradas,
	hour(v.fecha_venta) as hora_venta
from ventas v
group by hora_venta
order by veces_compradas desc;

-- 14.
SELECT 
    p.nombre_promocion,
    cat.nombre AS categoria,
    prod.nombre AS producto,
    act.fecha_inicio AS inicio_campania,
    act.fecha_fin AS fin_campania,
    CASE
        WHEN v.fecha_venta BETWEEN DATE_SUB(act.fecha_inicio, INTERVAL DATEDIFF(act.fecha_fin, act.fecha_inicio) DAY) AND act.fecha_inicio THEN '1. Antes de la Promoción'
        WHEN v.fecha_venta BETWEEN act.fecha_inicio AND act.fecha_fin THEN '2. Durante la Promoción'
        WHEN v.fecha_venta BETWEEN act.fecha_fin AND DATE_ADD(act.fecha_fin, INTERVAL DATEDIFF(act.fecha_fin, act.fecha_inicio) DAY) THEN '3. Después de la Promoción'
    END AS periodo_evaluado,
    COUNT(DISTINCT v.id_venta) AS total_pedidos,
    SUM(dv.cantidad) AS unidades_vendidas,
    ROUND(SUM(dv.cantidad * dv.precio_unitario_congelado), 2) AS ingresos_totales
FROM activaciones_promocion act
JOIN promociones p ON act.id_promocion = p.id_promocion
JOIN categorias cat ON act.id_categoria = cat.id_categoria
JOIN productos prod ON prod.id_categoria = cat.id_categoria
JOIN detalle_ventas dv ON dv.id_producto = prod.id_producto
JOIN ventas v ON dv.id_venta = v.id_venta
WHERE v.estado != 'Cancelado'
GROUP BY p.nombre_promocion, cat.nombre, prod.nombre, act.fecha_inicio, act.fecha_fin, periodo_evaluado
HAVING periodo_evaluado IS NOT NULL
ORDER BY p.nombre_promocion, act.fecha_inicio, prod.nombre, periodo_evaluado;

-- 15.
create temporary table primera_compra
select id_cliente, min(date_format(fecha_venta, '%Y-%m')) as mes_cohorte
from ventas
where estado != 'cancelado'
group by id_cliente;

select 
    pc.mes_cohorte as cohorte,
    date_format(v.fecha_venta, '%Y-%m') as mes_actividad,
    count(distinct v.id_cliente) as clientes_activos
from ventas v
join primera_compra pc on v.id_cliente = pc.id_cliente
where v.estado != 'cancelado'
group by pc.mes_cohorte, date_format(v.fecha_venta, '%Y-%m')
order by cohorte, mes_actividad;


-- 16. 
select
	p.nombre as producto,
	sum(p.precio - p.costo) as Revenue
from productos p
group by p.nombre, p.id_producto;

-- 17.
select 
    id_cliente,
    count(*) as compras_totales,
    round(avg(abs(datediff(fecha_venta, fecha_anterior))), 1) as dias_promedio_entre_compras
from (
    select 
        id_cliente,
        fecha_venta,
        lag(fecha_venta) over(partition by id_cliente order by fecha_venta) as fecha_anterior
    from ventas
    where estado != 'cancelado'
) ventas_secuenciales
where fecha_anterior is not null
group by id_cliente;

-- 18.
select
	nombre as producto,
	p.visitas,
	coalesce(sum(dv.cantidad)) as veces_compradas
from productos p 
left join detalle_ventas dv  on p.id_producto = dv.id_producto
left join ventas v on v.id_venta = dv.id_venta and v.estado != 'Cancelado'
group by p.id_producto , p.nombre, p.visitas;

-- 19.
select 
    c.nombre,
    datediff(
        (select max(fecha_venta) from ventas), 
        max(v.fecha_venta)
    ) as recencia,
    count(distinct v.id_venta) as frecuencia,
    round(sum(dv.cantidad * dv.precio_unitario_congelado ), 2) as monto
from ventas v
join detalle_ventas dv on v.id_venta = dv.id_venta
join clientes c on v.id_cliente = c.id_cliente 
where v.estado != 'cancelado'
group by v.id_cliente
order by recencia asc, frecuencia desc;

-- 20.
with unidades_por_mes as (
    select 
        date_format(v.fecha_venta, '%Y-%m') as mes,
        sum(dv.cantidad) as total_unidades
    from ventas v
    join detalle_ventas dv on v.id_venta = dv.id_venta
    join productos p on dv.id_producto = p.id_producto
    where p.id_categoria = 4
      and v.estado != 'cancelado'
    group by date_format(v.fecha_venta, '%Y-%m')
    order by mes desc
    limit 3
)
select 
    round(avg(total_unidades), 0) as prediccion_unidades_proximo_mes
from unidades_por_mes;
