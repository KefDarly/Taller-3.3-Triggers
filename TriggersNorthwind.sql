
---------------------------------------------------------------------
--Triggers Nortwhind 
--autores: Chuquitapa Flores Kefren Darly - Sebastiand Achahui Zans
--Docente: Hugo Espetia Huamanga
--17/06/2026
--Modelado de base de datos
-------------------------------------------------------------------

--TRIGGER 1: trg_Products_AuditPrice (Auditoría de Precios)
-- Crear tabla de auditoría si no existe
USE Northwind;
GO

-- Crear tabla de auditoría si no existe
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'ProductPriceAudit')
BEGIN
    CREATE TABLE ProductPriceAudit (
        AuditID INT IDENTITY(1,1) PRIMARY KEY,
        ProductID INT NOT NULL,
        OldPrice MONEY NULL,
        NewPrice MONEY NOT NULL,
        ChangeDate DATETIME NOT NULL DEFAULT GETDATE(),
        ChangedBy NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        ActionType NVARCHAR(10) NOT NULL
    );
    PRINT 'Tabla ProductPriceAudit creada.';
END
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_Products_AuditPrice')
    DROP TRIGGER trg_Products_AuditPrice;
GO

-- Crear el trigger
CREATE TRIGGER trg_Products_AuditPrice
ON Products
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF (UPDATE(UnitPrice) OR EXISTS (SELECT 1 FROM inserted))
    BEGIN
        INSERT INTO ProductPriceAudit (ProductID, OldPrice, NewPrice, ActionType)
        SELECT
            i.ProductID,
            d.UnitPrice AS OldPrice,
            i.UnitPrice AS NewPrice,
            CASE WHEN d.ProductID IS NULL THEN 'INSERT' ELSE 'UPDATE' END AS ActionType
        FROM inserted i
        LEFT JOIN deleted d ON i.ProductID = d.ProductID;
    END
END;
GO

PRINT 'Trigger trg_Products_AuditPrice creado exitosamente.';
GO

---------------------------------------
--Pruebaaaaaaaaaa-------------
USE Northwind;
GO

-- 1. Ver los productos actuales
SELECT ProductID, ProductName, UnitPrice FROM Products WHERE ProductID IN (1, 78);

-- 2. Insertar un nuevo producto (activa el trigger)
INSERT INTO Products (ProductName, SupplierID, CategoryID, QuantityPerUnit, UnitPrice, UnitsInStock, Discontinued)
VALUES ('Producto Prueba Trigger 1', 1, 1, '10 units', 25.00, 100, 0);

-- 3. Ver el registro en la tabla de auditoría
SELECT * FROM ProductPriceAudit;

-- 4. Actualizar el precio del producto recién insertado
UPDATE Products SET UnitPrice = 30.00 WHERE ProductName = 'Producto Prueba Trigger 1';

-- 5. Ver nuevamente la auditoría
SELECT * FROM ProductPriceAudit;

-- 6. Actualizar el precio de un producto existente (Chai)
UPDATE Products SET UnitPrice = 20.00 WHERE ProductID = 1;

-- 7. Ver la auditoría final
SELECT * FROM ProductPriceAudit;

--Trigger 2: trg_Products_CheckStock (Control de Stock Negativo)
-------------------------------------------------------------
USE Northwind;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_Products_CheckStock')
    DROP TRIGGER trg_Products_CheckStock;
GO

CREATE TRIGGER trg_Products_CheckStock
ON Products
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(UnitsInStock)
    BEGIN
        IF EXISTS (SELECT 1 FROM inserted WHERE UnitsInStock < 0)
        BEGIN
            RAISERROR('El stock de un producto no puede ser negativo.', 16, 1);
            ROLLBACK TRANSACTION;
        END
    END
END;
GO

PRINT 'Trigger trg_Products_CheckStock creado exitosamente.';
GO

--Pruebaaaaaaaa-------------------
USE Northwind;
GO

-- 1. Ver el stock actual del producto
SELECT ProductID, ProductName, UnitsInStock FROM Products WHERE ProductID = 1;

-- 2. Intentar establecer stock negativo (DEBERÍA DAR ERROR)
BEGIN TRY
    UPDATE Products SET UnitsInStock = -5 WHERE ProductID = 1;
    PRINT 'Actualización exitosa (no debería pasar)';
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;

-- 3. Verificar que el stock NO cambió
SELECT ProductID, ProductName, UnitsInStock FROM Products WHERE ProductID = 1;

-- 4. Actualizar stock a un valor válido (DEBERÍA FUNCIONAR)
UPDATE Products SET UnitsInStock = 50 WHERE ProductID = 1;

-- 5. Verificar que el stock cambió correctamente
SELECT ProductID, ProductName, UnitsInStock FROM Products WHERE ProductID = 1;

---------------------------------------------------------------------------------------
--Trigger 3: trg_Products_UpdateOrderDetailsPrice (Actualización de Precios en Pedidos)
--------------------------------------------------------------------------------------
USE Northwind;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_Products_UpdateOrderDetailsPrice')
    DROP TRIGGER trg_Products_UpdateOrderDetailsPrice;
GO

CREATE TRIGGER trg_Products_UpdateOrderDetailsPrice
ON Products
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(UnitPrice)
    BEGIN
        UPDATE od
        SET od.UnitPrice = i.UnitPrice
        FROM [Order Details] od
        INNER JOIN inserted i ON od.ProductID = i.ProductID
        INNER JOIN Orders o ON od.OrderID = o.OrderID
        WHERE o.ShippedDate IS NULL;
    END
END;
GO

PRINT 'Trigger trg_Products_UpdateOrderDetailsPrice creado exitosamente.';
GO

------------------
--Pruebaaaaaaaaaaaaa------
USE Northwind;
GO

-- 1. Ver los pedidos no enviados que contienen el producto
SELECT o.OrderID, o.ShippedDate, od.ProductID, od.UnitPrice, p.ProductName
FROM Orders o
JOIN [Order Details] od ON o.OrderID = od.OrderID
JOIN Products p ON od.ProductID = p.ProductID
WHERE o.ShippedDate IS NULL AND od.ProductID = 11;

-- 2. Ver el precio actual del producto
SELECT ProductID, ProductName, UnitPrice FROM Products WHERE ProductID = 11;

-- 3. Cambiar el precio del producto
UPDATE Products SET UnitPrice = 25.00 WHERE ProductID = 11;

-- 4. Verificar que el precio en los detalles del pedido se actualizó
SELECT o.OrderID, o.ShippedDate, od.ProductID, od.UnitPrice, p.ProductName
FROM Orders o
JOIN [Order Details] od ON o.OrderID = od.OrderID
JOIN Products p ON od.ProductID = p.ProductID
WHERE o.ShippedDate IS NULL AND od.ProductID = 11;

-------------------------------------------------------------------------------
--Trigger 4: trg_OrderDetails_UpdateOrderTotal (Actualización del Total del Pedido)
--------------------------------------------------------------------------------
USE Northwind;
GO

-- Agregar columna TotalAmount si no existe
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'Orders' AND COLUMN_NAME = 'TotalAmount')
BEGIN
    ALTER TABLE Orders ADD TotalAmount MONEY NULL;
    PRINT 'Columna TotalAmount añadida a Orders.';
END
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_OrderDetails_UpdateOrderTotal')
    DROP TRIGGER trg_OrderDetails_UpdateOrderTotal;
GO

CREATE TRIGGER trg_OrderDetails_UpdateOrderTotal
ON [Order Details]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE o
    SET o.TotalAmount = (
        SELECT SUM(od.UnitPrice * od.Quantity * (1 - od.Discount))
        FROM [Order Details] od
        WHERE od.OrderID = o.OrderID
    )
    FROM Orders o
    WHERE o.OrderID IN (SELECT OrderID FROM inserted)
       OR o.OrderID IN (SELECT OrderID FROM deleted);
END;
GO

PRINT 'Trigger trg_OrderDetails_UpdateOrderTotal creado exitosamente.';
GO

----------------------------------------------------------------------------
--Pruebaaaaaaaaaaaa-----------------------------------------

USE Northwind;
GO

-- 1. Ver el total actual del pedido
SELECT OrderID, TotalAmount FROM Orders WHERE OrderID = 10248;

-- 2. Insertar un nuevo detalle de pedido
INSERT INTO [Order Details] (OrderID, ProductID, UnitPrice, Quantity, Discount)
VALUES (10248, 75, 7.75, 10, 0);

-- 3. Verificar que el total se actualizó
SELECT OrderID, TotalAmount FROM Orders WHERE OrderID = 10248;

-- 4. Eliminar el detalle insertado
DELETE FROM [Order Details] WHERE OrderID = 10248 AND ProductID = 75;

-- 5. Verificar que el total volvió al original
SELECT OrderID, TotalAmount FROM Orders WHERE OrderID = 10248;

---------------------------------------------------------------------------------------------------------------
--Trigger 5: trg_Products_PreventDeleteIfInOpenOrders (Prevenir Eliminación de Productos en Pedidos Pendientes)
-----------------------------------------------------------------------------------------------------------------

USE Northwind;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_Products_PreventDeleteIfInOpenOrders')
    DROP TRIGGER trg_Products_PreventDeleteIfInOpenOrders;
GO

CREATE TRIGGER trg_Products_PreventDeleteIfInOpenOrders
ON Products
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN [Order Details] od ON d.ProductID = od.ProductID
        INNER JOIN Orders o ON od.OrderID = o.OrderID
        WHERE o.ShippedDate IS NULL
    )
    BEGIN
        RAISERROR('No se puede eliminar un producto que tiene pedidos pendientes.', 16, 1);
        ROLLBACK TRANSACTION;
    END
    ELSE
    BEGIN
        DELETE p
        FROM Products p
        INNER JOIN deleted d ON p.ProductID = d.ProductID;
    END
END;
GO

PRINT 'Trigger trg_Products_PreventDeleteIfInOpenOrders creado exitosamente.';
GO


-------------------------------------------------------------------------------------------------------
--Pruebaaaaaaaaaaaaaaaaaaaaaaaaaa---------------------------------------------------------------------

USE Northwind;
GO

-- 1. Encontrar un producto en un pedido no enviado
SELECT DISTINCT p.ProductID, p.ProductName, o.OrderID, o.ShippedDate
FROM Products p
JOIN [Order Details] od ON p.ProductID = od.ProductID
JOIN Orders o ON od.OrderID = o.OrderID
WHERE o.ShippedDate IS NULL;

-- 2. Intentar eliminar el producto (DEBERÍA DAR ERROR)
BEGIN TRY
    DELETE FROM Products WHERE ProductID = 11;
    PRINT 'Producto eliminado (no debería pasar)';
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;

-- 3. Verificar que el producto sigue existiendo
SELECT ProductID, ProductName FROM Products WHERE ProductID = 11;