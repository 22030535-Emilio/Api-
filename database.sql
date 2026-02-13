-- database.sql
CREATE DATABASE IF NOT EXISTS topicosweb;
USE topicosweb;

-- Crear tabla de usuarios
CREATE TABLE IF NOT EXISTS usuarios (
    id INT AUTO_INCREMENT PRIMARY KEY,
    n_control VARCHAR(9),
    name VARCHAR(200) NOT NULL,
    entry_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Crear tabla de productos (se mantiene)
CREATE TABLE IF NOT EXISTS productos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    price DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Insertar datos de ejemplo para usuarios
INSERT INTO usuarios (n_control, name) VALUES
('A12345678', 'Juan Pérez'),
('B87654321', 'María García'),
('C11223344', 'Carlos López')
ON DUPLICATE KEY UPDATE name=name;

-- Insertar datos de ejemplo para productos
INSERT INTO productos (sku, name, description, price, stock) VALUES
('SKU001', 'Laptop HP Pavilion', 'Laptop HP Pavilion 15.6" Intel Core i5, 8GB RAM, 512GB SSD', 8500.00, 10),
('SKU002', 'Mouse Inalámbrico Logitech', 'Mouse inalámbrico Logitech M235, color negro', 350.00, 50),
('SKU003', 'Teclado Mecánico Redragon', 'Teclado mecánico gamer Redragon Kumara K552', 1200.00, 25),
('SKU004', 'Monitor Samsung 24"', 'Monitor Samsung LED 24" FHD, 75Hz', 3200.00, 15),
('SKU005', 'Disco Duro Externo 1TB', 'Disco duro externo WD Elements 1TB USB 3.0', 1400.00, 30)
ON DUPLICATE KEY UPDATE name=name;