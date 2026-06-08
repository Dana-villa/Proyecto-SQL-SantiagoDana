# Proyecto de Base de Datos para un E-commerce

## 📝 Descripción del Proyecto
Este proyecto consiste en el diseño, desarrollo e implementación de una base de datos relacional robusta para gestionar las operaciones de una plataforma de comercio electrónico (E-commerce). La solución abarca desde la definición del esquema básico y la carga de datos, hasta la automatización de procesos de negocio mediante el uso de lógica avanzada en el servidor, incluyendo consultas complejas, funciones personalizadas, triggers de auditoría, eventos programados y procedimientos almacenados transaccionales.

---

## 👥 Integrantes del Equipo
* **Santiago Domínguez**
* **Dana Villamizar**

---

## 📂 Estructura del Proyecto
El repositorio está organizado de la siguiente manera dentro del directorio principal:

```text
PROYECTO-SQL/
├── puntos-sql/
│   ├── 02_Consultas_Avanzadas.sql
│   ├── 03_Funciones.sql
│   ├── 04_Seguridad.sql
│   ├── 05_Triggers.sql
│   ├── 06_Eventos.sql
│   └── 07_Procedimientos_Almacenados.sql
├── 01_Esquema_y_Datos.sql
└── README.md
```

## 🚀 Flujo de Implementación y Ejecución

Para garantizar la integridad referencial de la base de datos y evitar conflictos con las restricciones de llaves foráneas (`FOREIGN KEY`), los scripts deben ejecutarse estrictamente en el orden secuencial que se detalla a continuación:

### 📦 Phase 1: Estructura Base y Datos Primarios
Ejecute el script raíz en su terminal o cliente de base de datos (MySQL Workbench, DBeaver, etc.) para inicializar el esquema base y poblar los catálogos del sistema.

* 📂 **`01_Esquema_y_Datos.sql`**
    > *Crea el modelo relacional completo (tablas, llaves primarias, foráneas y restricciones `CHECK`) e inserta los datos iniciales de prueba.*

---

### ⚙️ Phase 2: Capa de Lógica Avanzada y Automatización
Una vez levantada la infraestructura base, navegue a la carpeta `/puntos-sql` e implemente los componentes de software en el siguiente orden numérico exacto:

| Orden | Archivo Script | Propósito y Componente |
| :---: | :--- | :--- |
| **02** | `02_Consultas_Avanzadas.sql` | Despliegue de queries analíticas, reportes gerenciales y segmentación de datos. |
| **03** | `03_Funciones.sql` | Reglas de negocio encapsuladas en funciones deterministas y de cálculo global. |
| **04** | `04_Seguridad.sql` | Gestión de privilegios, control de accesos por roles y aislamiento de datos de usuarios. |
| **05** | `05_Triggers.sql` | Disparadores automatizados para auditoría forense interna y validaciones reactivas. |
| **06** | `06_Eventos.sql` | Demonios y tareas programadas en el servidor para el cálculo de KPIs y purga de logs. |
| **07** | `07_Procedimientos_Almacenados.sql` | Rutinas transaccionales complejas (`START TRANSACTION`, `COMMIT`, `ROLLBACK`). |

---