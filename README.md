# Práctica 1: Arquitectura Multidimensional y Matriz STM

**Universidad Tecnológica de Querétaro (UTEQ)**
**Asignatura:** Extracción de Conocimiento en Bases de Datos
*Alumno:* Luis Abraham Camacho Durán

---

## Descripción General

Este proyecto implementa un Data Warehouse basado en una arquitectura multidimensional (modelo estrella) a partir del dataset público **"Ecommerce Data"** disponible en Kaggle. El objetivo es transformar datos transaccionales crudos de una tienda en línea del Reino Unido en un modelo analítico robusto que permita la extracción de conocimiento mediante consultas OLAP.

El proceso sigue la metodología **CRISP-DM**, comenzando con una fase de comprensión del dato (*Data Understanding*) que es indispensable para garantizar la calidad del modelo final.

---

## Dataset

- **Fuente:** [Ecommerce Data - Kaggle](https://www.kaggle.com/datasets/carrie1/ecommerce-data)
- **Contenido:** Transacciones de ventas de un retailer online con sede en el Reino Unido, registradas entre diciembre de 2010 y diciembre de 2011.
- **Volumen:** ~541,909 registros, 8 columnas.
- **Campos principales:** `InvoiceNo`, `StockCode`, `Description`, `Quantity`, `InvoiceDate`, `UnitPrice`, `CustomerID`, `Country`.

---

## Fase 1: Data Understanding y Detección de Anomalías

Antes de diseñar el Data Warehouse, se realizó un análisis de calidad del dato (*Data Profiling*) sobre el dataset crudo. Este paso es crítico porque los problemas no tratados en la fuente se propagan al modelo analítico, comprometiendo la confiabilidad de los reportes de negocio.

Se identificaron tres problemas principales:

---

### 1. Valores Nulos en `CustomerID`

**Problema:**
Aproximadamente el **25% de las transacciones** (~135,000 registros) no tienen un identificador de cliente (`CustomerID` = NaN). Esto ocurre principalmente en ventas presenciales o pedidos realizados sin registro previo en el sistema.

**Justificación del impacto:**
En el modelo dimensional, `CustomerID` es la clave foránea que vincula la tabla de hechos (`FactVentas`) con la dimensión `DimCliente`. Si se omiten o eliminan estos registros, se pierde el 25% del volumen de ventas real, lo que produce métricas de negocio inexactas (ingresos totales, número de pedidos, etc.). Por otro lado, si se dejan como NULL, las consultas analíticas que filtren o agrupen por cliente generarán errores o resultados inconsistentes.

**Solución en el ETL:**
Asignar un registro especial **"Cliente Genérico"** (ej. `CustomerID = 0`, `CustomerName = 'Unknown'`) en la dimensión `DimCliente`. Así, todas las transacciones sin cliente conocido se relacionan a este registro centinela, preservando la integridad referencial del modelo y el 100% del volumen de ventas en los reportes financieros.

---

### 2. Cantidades y Precios Negativos (`Quantity`, `UnitPrice`)

**Problema:**
El dataset contiene dos tipos de registros problemáticos en las columnas numéricas:
- **Cantidades negativas (`Quantity < 0`):** Corresponden a devoluciones y cancelaciones. Los registros de cancelación se identifican porque su `InvoiceNo` comienza con la letra `'C'` (ej. `C536379`).
- **Precios unitarios en cero (`UnitPrice = 0`):** Registros de ajuste, muestras gratuitas o errores de captura que no representan una venta real.

**Justificación del impacto:**
La métrica principal del Data Warehouse es el **ingreso por venta**, calculado como `SalesAmount = Quantity * UnitPrice`. Si estos registros se cargan sin tratamiento:
- Las cancelaciones restan directamente a los totales de ingresos sin un tratamiento contable explícito.
- Los registros con precio cero inflan el conteo de transacciones sin contribuir al ingreso real.
- Los reportes financieros —como ingresos mensuales o valor por cliente— arrojarán cifras incorrectas que no reflejan la realidad del negocio.

**Solución en el ETL:**
- **Cancelaciones:** Filtrar y dirigir los registros con `Quantity < 0` o `InvoiceNo LIKE 'C%'` a una tabla de hechos separada (`FactDevoluciones`) o excluirlos del flujo principal, dependiendo del requerimiento analítico.
- **Precio cero:** Filtrar registros con `UnitPrice <= 0` antes de la carga, o marcarlos con una bandera para excluirlos de los cálculos de ingreso.

---

### 3. Formatos de Fecha no Estándar (`InvoiceDate`)

**Problema:**
El campo `InvoiceDate` está almacenado como cadena de texto con el formato `MM/DD/YYYY H:MM` (ej. `"12/1/2010 8:26"`). Este formato mezcla fecha y hora en un solo campo de tipo texto, lo que impide su uso directo como clave en análisis temporales.

**Justificación del impacto:**
El análisis de series de tiempo es uno de los principales objetivos de un Data Warehouse de ecommerce (tendencias de ventas por mes, estacionalidad, comparación año a año). Si `InvoiceDate` permanece como texto:
- No se puede ordenar cronológicamente de forma confiable.
- No es posible filtrar por rangos de fechas con rendimiento adecuado.
- Es imposible construir la **dimensión de Tiempo** (`DimTiempo`), que es el eje central de cualquier análisis OLAP temporal.

**Solución en el ETL:**
Parsear el campo de texto a un tipo `TIMESTAMP` durante la transformación y generar la dimensión `DimTiempo` con los siguientes atributos derivados:

| Atributo      | Ejemplo        |
|---------------|----------------|
| `DateKey`     | `20101201`     |
| `Year`        | `2010`         |
| `Quarter`     | `Q4`           |
| `Month`       | `12`           |
| `MonthName`   | `December`     |
| `Week`        | `48`           |
| `Day`         | `1`            |
| `DayOfWeek`   | `Wednesday`    |

---

## Arquitectura del Data Warehouse

El modelo implementado sigue el esquema **estrella (Star Schema)**, con una tabla de hechos central y dimensiones desnormalizadas para optimizar el rendimiento de las consultas analíticas.

```
         DimCliente
             |
DimTiempo -- FactVentas -- DimProducto
             |
          DimGeografia
```

### Tabla de Hechos: `FactVentas`

| Columna         | Tipo      | Descripción                          |
|-----------------|-----------|--------------------------------------|
| `SalesKey`      | INT (PK)  | Clave surrogada de la transacción    |
| `DateKey`       | INT (FK)  | Referencia a `DimTiempo`             |
| `CustomerKey`   | INT (FK)  | Referencia a `DimCliente`            |
| `ProductKey`    | INT (FK)  | Referencia a `DimProducto`           |
| `GeographyKey`  | INT (FK)  | Referencia a `DimGeografia`          |
| `Quantity`      | INT       | Unidades vendidas                    |
| `UnitPrice`     | DECIMAL   | Precio unitario                      |
| `SalesAmount`   | DECIMAL   | Ingreso total (Quantity * UnitPrice) |

---

## Tecnologías Utilizadas

- **Base de datos:** PostgreSQL (Neon)
- **ETL / Transformación:** SQL + Python (pandas)
- **Dataset fuente:** CSV (Kaggle)

---

## Estructura del Repositorio

```
ecommerce-analytics-uteq/
├── README.md               # Este archivo
├── data/
│   └── ecommerce_data.csv  # Dataset fuente (no incluido en el repo)
├── sql/
│   ├── create_schema.sql   # DDL del modelo dimensional
│   ├── etl_load.sql        # Scripts de carga y transformación
│   └── queries_olap.sql    # Consultas analíticas de ejemplo
└── notebooks/
    └── data_profiling.ipynb # Análisis exploratorio del dataset
```
