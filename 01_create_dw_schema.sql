
CREATE SCHEMA IF NOT EXISTS dw_analytics;

--Dimensión de Clientes
CREATE TABLE dw_analytics.dim_clientes (
    id_cliente_sk SERIAL PRIMARY KEY,
    codigo_cliente_origen VARCHAR(50) NOT NULL,
    pais VARCHAR(100)
);

--Dimensión de Productos
CREATE TABLE dw_analytics.dim_productos (
    id_producto_sk SERIAL PRIMARY KEY,
    codigo_stock_origen VARCHAR(50) NOT NULL,
    descripcion VARCHAR(255)
);

--Dimensión de Tiempo
CREATE TABLE dw_analytics.dim_tiempo (
    id_tiempo_sk SERIAL PRIMARY KEY,
    fecha DATE NOT NULL,
    anio INT NOT NULL,
    mes INT NOT NULL,
    dia INT NOT NULL
);

--Tabla de Hechos (Ventas)
CREATE TABLE dw_analytics.fact_ventas (
    id_venta_sk SERIAL PRIMARY KEY,
    id_cliente_sk INT NOT NULL,
    id_producto_sk INT NOT NULL,
    id_tiempo_sk INT NOT NULL,
    numero_factura VARCHAR(50) NOT NULL,
    cantidad INT NOT NULL,
    precio_unitario DECIMAL(10, 2) NOT NULL,
    monto_total DECIMAL(12, 2) NOT NULL,
    es_devolucion BOOLEAN DEFAULT FALSE,
    
    --Restricciones de Integridad
    CONSTRAINT fk_cliente FOREIGN KEY (id_cliente_sk) REFERENCES dw_analytics.dim_clientes (id_cliente_sk),
    CONSTRAINT fk_producto FOREIGN KEY (id_producto_sk) REFERENCES dw_analytics.dim_productos (id_producto_sk),
    CONSTRAINT fk_tiempo FOREIGN KEY (id_tiempo_sk) REFERENCES dw_analytics.dim_tiempo (id_tiempo_sk)
);