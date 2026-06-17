
--------------------------------------------------------------------
--Triggers Pubs 
--autores: Chuquitapa Flores Kefren Darly - Sebastiand Achahui Zans
--Docente: Hugo Espetia Huamanga
--17/06/2026
--Modelado de base de datos
-------------------------------------------------------------------


---------------------------------------------------------------------------
--Triger 1: trg_authors_CheckSingleContract (Control de Contratos Únicos)
--------------------------------------------------------------------------
USE Pubs;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_authors_CheckSingleContract')
    DROP TRIGGER trg_authors_CheckSingleContract;
GO

CREATE TRIGGER trg_authors_CheckSingleContract
ON authors
INSTEAD OF INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.contract = 1
          AND EXISTS (
              SELECT 1
              FROM authors a
              WHERE a.au_id = i.au_id
                AND a.contract = 1
          )
    )
    BEGIN
        RAISERROR('Este autor ya tiene un contrato activo. No se puede tener más de uno.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        UPDATE a
        SET a.au_lname = i.au_lname,
            a.au_fname = i.au_fname,
            a.phone = i.phone,
            a.address = i.address,
            a.city = i.city,
            a.state = i.state,
            a.zip = i.zip,
            a.contract = i.contract
        FROM authors a
        INNER JOIN inserted i ON a.au_id = i.au_id;

        INSERT INTO authors (au_id, au_lname, au_fname, phone, address, city, state, zip, contract)
        SELECT au_id, au_lname, au_fname, phone, address, city, state, zip, contract
        FROM inserted i
        WHERE NOT EXISTS (SELECT 1 FROM authors a WHERE a.au_id = i.au_id);
    END
END;
GO

PRINT 'Trigger trg_authors_CheckSingleContract creado exitosamente.';
GO

------------------------------------------------------------------------------------------------------------
--Pruebaaaaaaaaaaaaaaaaaaaaa-------------------------------------------------------------------------------

USE Pubs;
GO

-- 1. Ver los autores y su estado de contrato
SELECT au_id, au_lname, au_fname, contract 
FROM authors 
WHERE au_id IN ('172-32-1176', '213-46-8915');

-- 2. Intentar asignar contrato a un autor que ya tiene uno (DEBERÍA FALLAR)
BEGIN TRY
    UPDATE authors SET contract = 1 WHERE au_id = '172-32-1176';
    PRINT 'Actualización exitosa (no debería pasar)';
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;

-- 3. Intentar asignar contrato a un autor que NO tiene uno (DEBERÍA FUNCIONAR)
BEGIN TRY
    UPDATE authors SET contract = 1 WHERE au_id = '213-46-8915';
    PRINT 'Actualización exitosa';
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;

-- 4. Verificar el estado final
SELECT au_id, au_lname, au_fname, contract 
FROM authors 
WHERE au_id IN ('172-32-1176', '213-46-8915');

----------------------------------------------------------------------------------
--Trigger 2: trg_sales_UpdateYTDSales (Actualización de Ventas Acumuladas)
------------------------------------------------------------------------------------
USE Pubs;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_sales_UpdateYTDSales')
    DROP TRIGGER trg_sales_UpdateYTDSales;
GO

CREATE TRIGGER trg_sales_UpdateYTDSales
ON sales
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE t
    SET t.ytd_sales = ISNULL(t.ytd_sales, 0) + i.qty
    FROM titles t
    INNER JOIN inserted i ON t.title_id = i.title_id;
END;
GO

PRINT 'Trigger trg_sales_UpdateYTDSales creado exitosamente.';
GO

-------------------------------------------------------------------------------------------------
--Pruebaaaaaaaaaaaaaaaaaaaassssssssss------------------------------------------------------------

USE Pubs;
GO

-- 1. Ver las ventas actuales del título
SELECT title_id, title, ytd_sales FROM titles WHERE title_id = 'PS2091';

-- 2. Insertar una nueva venta
INSERT INTO sales (stor_id, ord_num, ord_date, qty, payterms, title_id)
VALUES ('7066', 'TEST123', GETDATE(), 50, 'Net 30', 'PS2091');

-- 3. Verificar que las ventas acumuladas se actualizaron
SELECT title_id, title, ytd_sales FROM titles WHERE title_id = 'PS2091';


---------------------------------------------------------------------------------------------------------
--Trigger 3: trg_titleauthor_CheckRoyaltySum (Verificación de Regalías)
-----------------------------------------------------------------------------------------------------------
USE Pubs;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_titleauthor_CheckRoyaltySum')
    DROP TRIGGER trg_titleauthor_CheckRoyaltySum;
GO

CREATE TRIGGER trg_titleauthor_CheckRoyaltySum
ON titleauthor
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @title_id tid;
    
    -- Obtener el title_id de las operaciones recientes
    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        SELECT TOP 1 @title_id = title_id FROM inserted;
    END
    ELSE IF EXISTS (SELECT 1 FROM deleted)
    BEGIN
        SELECT TOP 1 @title_id = title_id FROM deleted;
    END

    IF @title_id IS NOT NULL
    BEGIN
        IF (SELECT ISNULL(SUM(royaltyper), 0) FROM titleauthor WHERE title_id = @title_id) != 100
        BEGIN
            PRINT 'ADVERTENCIA: La suma de royaltyper para el título ' + @title_id + ' no es 100.';
        END
    END
END;
GO

PRINT 'Trigger trg_titleauthor_CheckRoyaltySum creado exitosamente.';
GO

--------------------------------------------------------------------------------------------------------------
--Pruebaaaaaaaaaaaaaaaaaaaa-----------------------------------------------------------------------------------

USE Pubs;
GO

-- 1. Ver la distribución actual de regalías para un título
SELECT title_id, au_id, royaltyper
FROM titleauthor
WHERE title_id = 'PS2091';

-- 2. Insertar un nuevo autor con royaltyper = 50
INSERT INTO titleauthor (au_id, title_id, au_ord, royaltyper)
VALUES ('267-41-2394', 'PS2091', 3, 50);

-- 3. Verificar la nueva distribución
SELECT title_id, au_id, royaltyper
FROM titleauthor
WHERE title_id = 'PS2091';

-- 4. Actualizar royaltyper a un valor que NO sume 100 (DEBERÍA MOSTRAR ADVERTENCIA)
UPDATE titleauthor SET royaltyper = 30 
WHERE au_id = '267-41-2394' AND title_id = 'PS2091';

-- 5. Verificar la suma total
SELECT title_id, SUM(royaltyper) AS TotalRoyalty
FROM titleauthor
WHERE title_id = 'PS2091'
GROUP BY title_id;

-- 6. Limpiar los datos de prueba
DELETE FROM titleauthor WHERE au_id = '267-41-2394' AND title_id = 'PS2091';

-----------------------------------------------------------------------------------------------
--Triger 4: trg_employee_AuditChanges (Auditoría de Empleados)
-----------------------------------------------------------------------------------------------
USE Pubs;
GO

-- Crear tabla de auditoría si no existe
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'EmployeeAudit')
BEGIN
    CREATE TABLE EmployeeAudit (
        AuditID INT IDENTITY(1,1) PRIMARY KEY,
        EmpID CHAR(9) NOT NULL,
        ChangeDate DATETIME NOT NULL DEFAULT GETDATE(),
        ChangedBy NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        OldFName VARCHAR(20),
        NewFName VARCHAR(20),
        OldLName VARCHAR(30),
        NewLName VARCHAR(30),
        OldJobID SMALLINT,
        NewJobID SMALLINT,
        OldPubID CHAR(4),
        NewPubID CHAR(4)
    );
    PRINT 'Tabla EmployeeAudit creada.';
END
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_employee_AuditChanges')
    DROP TRIGGER trg_employee_AuditChanges;
GO

CREATE TRIGGER trg_employee_AuditChanges
ON employee
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF (UPDATE(fname) OR UPDATE(lname) OR UPDATE(job_id) OR UPDATE(pub_id))
    BEGIN
        INSERT INTO EmployeeAudit (
            EmpID, OldFName, NewFName, OldLName, NewLName,
            OldJobID, NewJobID, OldPubID, NewPubID
        )
        SELECT
            i.emp_id,
            d.fname,
            i.fname,
            d.lname,
            i.lname,
            d.job_id,
            i.job_id,
            d.pub_id,
            i.pub_id
        FROM inserted i
        INNER JOIN deleted d ON i.emp_id = d.emp_id;
    END
END;
GO

PRINT 'Trigger trg_employee_AuditChanges creado exitosamente.';
GO

-------------------------------------------------------------------------------------------
--Pruebaaaaaaaaasaaaaaaaaasasaaaaaaaaaaaaaaaaaaaaaaa---------------------------------------

USE Pubs;
GO

-- 1. Ver la información actual de un empleado
SELECT emp_id, fname, lname, job_id, pub_id 
FROM employee 
WHERE emp_id = 'PTC11962M';

-- 2. Ver los trabajos disponibles
SELECT job_id, job_desc FROM jobs;

-- 3. Actualizar el trabajo del empleado
UPDATE employee SET job_id = 5 WHERE emp_id = 'PTC11962M';

-- 4. Verificar el registro de auditoría
SELECT EmpID, OldJobID, NewJobID, ChangeDate, ChangedBy
FROM EmployeeAudit
WHERE EmpID = 'PTC11962M';

-- 5. Actualizar el nombre del empleado
UPDATE employee SET fname = 'Phillip' WHERE emp_id = 'PTC11962M';

-- 6. Verificar nuevamente la auditoría
SELECT EmpID, OldFName, NewFName, OldLName, NewLName, OldJobID, NewJobID, ChangeDate
FROM EmployeeAudit
WHERE EmpID = 'PTC11962M';

-- 7. Actualizar la editorial del empleado
UPDATE employee SET pub_id = '1389' WHERE emp_id = 'PTC11962M';

-- 8. Ver el registro completo
SELECT * FROM EmployeeAudit WHERE EmpID = 'PTC11962M';

-- 9. Restaurar los datos originales (opcional)
UPDATE employee SET fname = 'Philip', job_id = 2, pub_id = '9952' WHERE emp_id = 'PTC11962M';

----------------------------------------------------------------------------------------------------------
--Trigger 5: trg_publishers_PreventDeleteIfHasTitles (Prevenir Eliminación de Editoriales con Títulos)
-----------------------------------------------------------------------------------------------------------
USE Pubs;
GO

-- Eliminar el trigger si ya existe
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_publishers_PreventDeleteIfHasTitles')
    DROP TRIGGER trg_publishers_PreventDeleteIfHasTitles;
GO

CREATE TRIGGER trg_publishers_PreventDeleteIfHasTitles
ON publishers
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN titles t ON d.pub_id = t.pub_id
    )
    BEGIN
        RAISERROR('No se puede eliminar una editorial que tiene títulos asociados.', 16, 1);
        ROLLBACK TRANSACTION;
    END
    ELSE
    BEGIN
        DELETE p
        FROM publishers p
        INNER JOIN deleted d ON p.pub_id = d.pub_id;
    END
END;
GO

PRINT 'Trigger trg_publishers_PreventDeleteIfHasTitles creado exitosamente.';
GO

-----------------------------------------------------------------------------------------------------
--PruebaaaaaaaaaaaaaasdasfdsAFSAFASAaaaaaaaaaaaaa---------------------------------------------------

USE Pubs;
GO

-- 1. Ver las editoriales y cuántos títulos tienen
SELECT p.pub_id, p.pub_name, COUNT(t.title_id) AS TotalTitulos
FROM publishers p
LEFT JOIN titles t ON p.pub_id = t.pub_id
GROUP BY p.pub_id, p.pub_name
ORDER BY TotalTitulos DESC;

-- 2. Intentar eliminar una editorial con títulos (DEBERÍA FALLAR)
BEGIN TRY
    DELETE FROM publishers WHERE pub_id = '1389';
    PRINT 'Editorial eliminada (no debería pasar)';
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;

-- 3. Verificar que la editorial sigue existiendo
SELECT pub_id, pub_name FROM publishers WHERE pub_id = '1389';

-- 4. Encontrar una editorial sin títulos
SELECT p.pub_id, p.pub_name, COUNT(t.title_id) AS TotalTitulos
FROM publishers p
LEFT JOIN titles t ON p.pub_id = t.pub_id
GROUP BY p.pub_id, p.pub_name
HAVING COUNT(t.title_id) = 0;

-- 5. Eliminar una editorial sin títulos (DEBERÍA FUNCIONAR)
-- Nota: Si no hay editorial sin títulos, esta parte no se ejecutará
BEGIN TRY
    -- Reemplazar '9999' con una editorial que no tenga títulos en tu base de datos
    IF EXISTS (SELECT 1 FROM publishers WHERE pub_id = '9999' 
               AND NOT EXISTS (SELECT 1 FROM titles WHERE pub_id = '9999'))
    BEGIN
        DELETE FROM publishers WHERE pub_id = '9999';
        PRINT 'Editorial eliminada exitosamente';
    END
    ELSE
    BEGIN
        PRINT 'No hay editoriales sin títulos para eliminar';
    END
END TRY
BEGIN CATCH
    PRINT 'Error: ' + ERROR_MESSAGE();
END CATCH;