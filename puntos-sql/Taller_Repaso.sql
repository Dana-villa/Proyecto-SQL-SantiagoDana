-- =================================================================================
-- EXAMEN DE PRÁCTICA 1: CONSULTA AVANZADA (ANÁLISIS DE CANASTA DE MERCADO)
-- =================================================================================

-- Le decimos al sistema qué base de datos vamos a utilizar
USE ecommerce_proyecto;

-- 1. Iniciamos la consulta de selección (SELECT) para extraer los nombres y el conteo
SELECT 
    p1.nombre AS producto_A,      -- Tomamos el nombre del primer producto y lo renombramos como 'producto_A'
    p2.nombre AS producto_B,      -- Tomamos el nombre del segundo producto y lo renombramos como 'producto_B'
    COUNT(*) AS veces_comprados_juntos -- Contamos cuántas filas (parejas) cumplen las condiciones y lo llamamos 'veces_comprados_juntos' [cite: 7, 8]

-- 2. Conectamos las tablas mediante combinaciones (JOINs)
FROM detalle_ventas dv1 

-- Unimos la tabla de detalles consigo misma (un AUTOCJOIN o SELF JOIN) usando un alias diferente ('dv2')
-- Esto permite emparejar cada fila de una venta con todas las demás filas de esa MISMA venta.
JOIN detalle_ventas dv2 
    ON dv1.id_venta = dv2.id_venta -- CONDICIÓN 1: Deben pertenecer a la misma compra (mismo carrito de compra) [cite: 6]
    
    -- ¡ESTA ES LA REGLA CLAVE PARA EVITAR DUPLICADOS! 
    -- Al usar el operador "MENOR QUE" (<) obligamos a que el ID del producto 1 sea estrictamente menor que el del producto 2.
    -- Así, si se compró el producto 5 y el producto 8 en la misma venta, el sistema solo guardará el par (5, 8). 
    -- Cuando intente evaluar la combinación inversa (8, 5), la condición "8 < 5" será falsa y la ignorará, eliminando duplicados por completo[cite: 9].
    AND dv1.id_producto < dv2.id_producto 

-- 3. Traemos los nombres reales de los productos conectando las tablas de catálogo
JOIN productos p1 
    ON dv1.id_producto = p1.id_producto -- Conectamos el ID numérico del primer producto con su nombre real
JOIN productos p2 
    ON dv2.id_producto = p2.id_producto -- Conectamos el ID numérico del segundo producto con su nombre real

-- 4. Agrupamos y ordenamos los resultados
GROUP BY p1.id_producto, p2.id_producto, p1.nombre, p2.nombre -- Agrupamos por las parejas únicas para que la función COUNT(*) pueda contar por grupos [cite: 10]
ORDER BY veces_comprados_juntos DESC; -- Ordenamos de Mayor a Menor frecuencia ('DESC' = Descendente)[cite: 8].

-- =================================================================================
-- EXAMEN DE PRÁCTICA 2: FUNCIÓN DEFINIDA POR EL USUARIO (DETERMINAR NIVEL DE LEALTAD)
-- =================================================================================

USE ecommerce_proyecto;

-- Eliminamos la función si ya existía previamente para evitar errores al volver a crearla
DROP FUNCTION IF EXISTS fn_DeterminarEstadoLealtad;

-- Cambiamos el delimitador a '//' para que el sistema procese todo el bloque de la función como una sola instrucción
DELIMITER //

-- Creamos la función especificando el parámetro que debe recibir entre paréntesis y el tipo de dato que va a retornar [cite: 14, 16]
CREATE FUNCTION fn_DeterminarEstadoLealtad(p_id_cliente INT) 
RETURNS VARCHAR(20) -- Especificamos que la salida será un texto corto de hasta 20 caracteres [cite: 16]
READS SQL DATA       -- Le informamos a MySQL que esta función va a leer datos guardados en las tablas
BEGIN
    -- DECLARACIÓN DE VARIABLES: Creamos casillas de memoria temporales para guardar los cálculos internos
    DECLARE v_gasto_total DECIMAL(12,2) DEFAULT 0.00; -- Aquí guardaremos la suma total de dinero del cliente [cite: 15]
    DECLARE v_nivel VARCHAR(20);                       -- Aquí guardaremos el texto del resultado final

    -- PASO 1: Sumar todo el dinero gastado por el cliente en compras que no estén canceladas [cite: 15]
    SELECT SUM(dv.cantidad * dv.precio_unitario_congelado) 
    INTO v_gasto_total -- Metemos el resultado de la suma dentro de nuestra variable 'v_gasto_total'
    FROM ventas v
    JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
    WHERE v.id_cliente = p_id_cliente   -- Filtramos para que solo sume lo del cliente que estamos consultando
      AND v.estado != 'cancelado';     -- Ignoramos las ventas canceladas por seguridad financiera.

    -- PASO 2: Evaluar las condiciones utilizando la estructura condicional 'CASE' [cite: 19]
    SET v_nivel = CASE 
        -- Condición A: Si la suma dio vacía (NULL) significa que el cliente no tiene compras en el sistema [cite: 17]
        WHEN v_gasto_total IS NULL OR v_gasto_total = 0 THEN 'Nuevo' [cite: 17]
        
        -- Condición B: Gasto menor a 500 [cite: 16]
        WHEN v_gasto_total < 500.00 THEN 'Bronce' [cite: 16]
        
        -- Condición C: Gasto entre 500 y 2000 (ambos inclusive) [cite: 16]
        WHEN v_gasto_total >= 500.00 AND v_gasto_total <= 2000.00 THEN 'Plata' [cite: 16]
        
        -- Condición D: Si no se cumple ninguna de las anteriores, significa que es mayor a 2000 [cite: 16]
        ELSE 'Oro' [cite: 16]
    END; -- Cerramos el bloque de condiciones 'CASE'

    -- PASO 3: Devolvemos la etiqueta final calculada al usuario o reporte que invocó la función [cite: 18]
    RETURN v_nivel;

END //

-- Devolvemos el delimitador al punto y coma estándar (;)
DELIMITER ;

-- =================================================================================
-- EXAMEN DE PRÁCTICA 3: PROCEDIMIENTO ALMACENADO (AJUSTE DE INVENTARIO)
-- Objetivo: Crear una tabla de historial/auditoría y un procedimiento seguro automatizado que modifique las existencias de un producto. Si el cambio da un número negativo, detiene todo y deshace el intento usando transacciones (START TRANSACTION y ROLLBACK).
-- =================================================================================

USE ecommerce_proyecto;

-- =========================================================================
-- PASO 1: Creación de la tabla de Auditoría exigida [cite: 30, 32]
-- =========================================================================
CREATE TABLE IF NOT EXISTS Auditoria_Stock (
    id_auditoria INT AUTO_INCREMENT PRIMARY KEY, -- Identificador único secuencial (1, 2, 3...) [cite: 30]
    id_producto INT NOT NULL,                    -- ID del producto que se modificó [cite: 30]
    cantidad_ajuste INT NOT NULL,                -- Cuántas unidades se sumaron o restaron [cite: 30]
    stock_anterior INT NOT NULL,                 -- El inventario que había antes del cambio [cite: 30]
    stock_nuevo INT NOT NULL,                    -- El inventario resultante [cite: 30]
    motivo VARCHAR(255) NOT NULL,                -- Razón del ajuste (ej: "Robo", "Daño", "Conteo físico") [cite: 25, 30]
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP,   -- Día y hora exacta automatizada del registro [cite: 30]
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) -- Conectamos con el catálogo de productos
);

-- =========================================================================
-- PASO 2: Creación del procedimiento almacenado seguro [cite: 26, 32]
-- =========================================================================
DROP PROCEDURE IF EXISTS sp_AjustarNivelStock;

DELIMITER //

-- Definimos los parámetros de entrada requeridos para poder operar [cite: 26]
CREATE PROCEDURE sp_AjustarNivelStock(
    IN p_id_producto INT,
    IN p_cantidad_ajuste INT, -- Puede recibir números positivos (sumar) o negativos (restar) [cite: 26]
    IN p_motivo VARCHAR(255)  -- Explicación obligatoria [cite: 26]
)
BEGIN
    -- DECLARACIÓN DE VARIABLES INTERNAS
    DECLARE v_stock_actual INT;
    DECLARE v_stock_final INT;

    -- MANEJADOR DE EXCEPCIONES (Manejo de Errores) [cite: 33]
    -- Esta regla le dice a MySQL: "Si algo falla críticamente durante el proceso (SQLEXCEPTION), ejecuta lo siguiente:"
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        -- 'ROLLBACK' cancela absolutamente todo lo que se haya hecho desde que se inició la transacción [cite: 31]
        -- Evita que los datos queden a medias si ocurre un corte eléctrico o un error inesperado.
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error crítico: La transacción ha sido cancelada (Rollback)';
    END;

    -- =====================================================================
    -- INICIO DE LA TRANSACCIÓN (Garantiza ATOMICIDAD: o se hace todo o nada) 
    -- =====================================================================
    START TRANSACTION; [cite: 31]

        -- 1. Buscamos el inventario actual del producto en el catálogo y lo guardamos temporalmente [cite: 29]
        SELECT stock INTO v_stock_actual FROM productos WHERE id_producto = p_id_producto;

        -- 2. Calculamos de forma matemática cuál sería el inventario final resultante
        SET v_stock_final = v_stock_actual + p_cantidad_ajuste;

        -- 3. VALIDACIÓN DE SEGURIDAD: El inventario en una empresa nunca puede ser menor que cero unidades [cite: 27]
        IF v_stock_final < 0 THEN
            -- 'SIGNAL SQLSTATE' detiene el código inmediatamente y genera una alerta roja personalizada [cite: 28]
            -- Al dispararse esto, la transacción se cancela y no se guarda ningún cambio en la base de datos[cite: 28, 31].
            SIGNAL SQLSTATE '45000' 
            SET MESSAGE_TEXT = 'Error: Operación cancelada. El ajuste resultaría en un stock negativo.'; [cite: 28]
        END IF;

        -- 4. Si la validación fue exitosa, actualizamos oficialmente la tabla de productos [cite: 29]
        UPDATE productos 
        SET stock = v_stock_final 
        WHERE id_producto = p_id_producto; [cite: 29]

        -- 5. Insertamos la bitácora o registro histórico en nuestra tabla de auditoría [cite: 30]
        INSERT INTO Auditoria_Stock (id_producto, cantidad_ajuste, stock_anterior, stock_nuevo, motivo)
        VALUES (p_id_producto, p_cantidad_ajuste, v_stock_actual, v_stock_final, p_motivo); [cite: 30]

    -- Guardamos de manera permanente y definitiva todos los cambios en el disco duro [cite: 31]
    COMMIT; [cite: 31]

END //

DELIMITER ;

-- =================================================================================
-- EXAMEN DE PRÁCTICA 4: TRIGGER (ALERTA DE STOCK BAJO)
-- Objetivo: Crear una tabla de alarmas y un centinela automatizado (Trigger) que se dispare solo cada vez que se modifique un producto. Si el nuevo inventario cae por debajo de 10 unidades, escribe una alerta para el departamento de compras de forma automática.
-- =================================================================================

USE ecommerce_proyecto;

-- =========================================================================
-- PASO 1: Creación de la tabla que guardará las alertas generadas [cite: 37, 41]
-- =========================================================================
CREATE TABLE IF NOT EXISTS Alertas_Stock (
    id_alerta INT AUTO_INCREMENT PRIMARY KEY, -- ID secuencial e irrepetible de la alerta [cite: 37]
    id_producto INT NOT NULL,                  -- ID del artículo en peligro [cite: 37]
    sku VARCHAR(20) NOT NULL,                  -- Código comercial del producto [cite: 37]
    stock_actual INT NOT NULL,                 -- Las pocas existencias que quedan en bodega [cite: 37]
    umbral_minimo INT NOT NULL,                -- El límite de peligro configurado (10) [cite: 37, 38]
    fecha_alerta TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- Cuándo saltó la alarma [cite: 37]
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto)
);

-- =========================================================================
-- PASO 2: Creación del Trigger (Disparador Automático) [cite: 36, 41]
-- =========================================================================
DROP TRIGGER IF EXISTS trg_send_stock_alert_on_low_stock;

DELIMITER //

-- Explicación técnica de la configuración:
-- 'AFTER UPDATE ON productos': Significa que el vigilante se esperará a que el cambio en la tabla ya se haya realizado exitosamente[cite: 36].
-- 'FOR EACH ROW': Obliga a evaluar individualmente cada producto si es que se actualizaron varios al mismo tiempo.
CREATE TRIGGER trg_send_stock_alert_on_low_stock
AFTER UPDATE ON productos
FOR EACH ROW
BEGIN
    -- EXPLICACIÓN DE CONCEPTOS CLAVE: 'OLD' vs 'NEW' [cite: 42]
    -- 'OLD' hace referencia a los datos que el producto tenía ANTES del cambio (Pasado)[cite: 42].
    -- 'NEW' hace referencia a los datos que el producto tiene AHORA MISMO después de guardado (Presente)[cite: 42].

    -- EVALUACIÓN DE REGLA DE NEGOCIO: [cite: 38]
    -- Evaluamos si el stock del presente ('NEW.stock') es menor o igual a 10 unidades[cite: 38].
    -- Agregamos un control extra inteligente: Validamos que anteriormente el stock haya sido mayor a 10 ('OLD.stock > 10') o que sea una inserción inicial baja. 
    -- Esto evita saturar la tabla con alertas repetidas cada vez que alguien modifique otra propiedad (como cambiar la descripción) de un producto que ya sabíamos que estaba agotado[cite: 40].
    IF NEW.stock <= 10 AND (OLD.stock > 10 OR OLD.stock IS NULL) THEN
        
        -- Si la condición se cumple, insertamos automáticamente la notificación en la tabla de alertas [cite: 39]
        INSERT INTO Alertas_Stock (id_producto, sku, stock_actual, umbral_minimo)
        VALUES (
            NEW.id_producto, -- Tomamos el ID del registro actualizado del presente [cite: 39]
            NEW.sku,         -- Tomamos el código SKU del presente [cite: 39]
            NEW.stock,       -- Registramos el valor crítico del stock actual [cite: 39]
            10               -- Dejamos asentado el umbral fijado por la empresa[cite: 38].
        );
        
    END IF;
END //

DELIMITER ;

-- =================================================================================
-- EXAMEN DE PRÁCTICA 5: EVENTO PROGRAMADO (AGREGACIÓN DE VENTAS DIARIAS)
-- Objetivo: Crear una tabla consolidada para agrupar estadísticas por día y programar una alarma cronometrada (EVENT) en el servidor para que corra de forma autónoma una vez al día calculando los cierres de caja cotidianos, optimizando el rendimiento de los reportes.
-- =================================================================================

USE ecommerce_proyecto;

-- =========================================================================
-- PASO 1: Encender el reloj interno de MySQL (Planificador de eventos) [cite: 52]
-- =========================================================================
-- Por defecto, el motor de eventos del servidor suele venir apagado ('OFF'). 
-- Es obligatorio indicarle que se encienda ('ON') para que empiece a escuchar los horarios programados[cite: 52].
SET GLOBAL event_scheduler = ON; [cite: 52]

-- =========================================================================
-- PASO 2: Creación de la tabla de Resumen de datos [cite: 47, 53]
-- =========================================================================
CREATE TABLE IF NOT EXISTS Resumen_Ventas_Diarias (
    fecha DATE PRIMARY KEY,                     -- La fecha del día actúa como llave primaria (no puede haber dos cierres de caja el mismo día) [cite: 47]
    total_ventas DECIMAL(14,2) NOT NULL,        -- Dinero total recaudado en bruto [cite: 47]
    numero_transacciones INT NOT NULL,         -- Cuántas compras únicas hicieron los clientes [cite: 47]
    total_productos_vendidos INT NOT NULL       -- Sumatoria física de la cantidad de mercancía despachada [cite: 47]
);

-- =========================================================================
-- PASO 3: Creación del Evento Programado (La tarea automática cronometrada) [cite: 46, 53]
-- =========================================================================
DROP EVENT IF EXISTS evt_aggregate_daily_sales_data;

DELIMITER //

-- Configuramos el evento dándole un nombre descriptivo [cite: 46]
CREATE EVENT evt_aggregate_daily_sales_data
-- 'ON SCHEDULE EVERY 1 DAY': Establece la frecuencia exacta de repetición del script[cite: 48].
-- Podemos añadir opcionalmente 'STARTS' si deseamos que se ejecute en una hora específica de la madrugada (ej: 23:59:00).
ON SCHEDULE EVERY 1 DAY 
DO 
BEGIN
    -- EXPLICACIÓN DE LA LÓGICA 'INSERT ... ON DUPLICATE KEY UPDATE': [cite: 51, 54]
    -- Esta estructura es extremadamente poderosa: intenta insertar un registro nuevo para el día de hoy. 
    -- Si el evento corre por primera vez en el día, lo guarda sin problemas. 
    -- Pero si por alguna razón el evento vuelve a ejecutarse el mismo día (reprogramación manual, mantenimiento), 
    -- en lugar de fallar y arrojar un error de "Llave primaria duplicada" debido a la columna 'fecha', el sistema saltará de forma inteligente a la sección 'UPDATE' 
    -- y actualizará con los datos más frescos las columnas correspondientes del registro existente[cite: 47, 51].

    INSERT INTO Resumen_Ventas_Diarias (fecha, total_ventas, numero_transacciones, total_productos_vendidos)
    SELECT 
        CURDATE(), -- 'CURDATE()' captura la fecha del calendario del sistema correspondiente al día de hoy.
        SUM(dv.cantidad * dv.precio_unitario_congelado), -- Multiplicamos y sumamos todo el dinero para obtener los totales [cite: 49, 54]
        COUNT(DISTINCT v.id_venta),                     -- 'COUNT(DISTINCT...)' cuenta cuántas facturas únicas e independientes existieron el día de hoy [cite: 49, 50]
        SUM(dv.cantidad)                                -- Sumamos las cantidades de ítems físicos movilizados [cite: 50]
    FROM ventas v
    JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
    -- Filtramos la información: Solo tomamos datos cuya fecha de venta coincida exactamente con la fecha del día de hoy [cite: 50]
    -- e ignoramos transacciones que hayan sido canceladas.
    WHERE DATE(v.fecha_venta) = CURDATE() 
      AND v.estado != 'cancelado'
    
    -- AQUÍ INICIA LA CLÁUSULA DE ACTUALIZACIÓN EN CASO DE DUPLICADOS: [cite: 51]
    ON DUPLICATE KEY UPDATE 
        total_ventas = VALUES(total_ventas),
        numero_transacciones = VALUES(numero_transacciones),
        total_productos_vendidos = VALUES(total_productos_vendidos); [cite: 51]

END //

DELIMITER ;