-- =====================================================
-- Індекси, безпека та адміністрування БД "Пункт прийому металобрухту"
-- Відповідно до Розділу 4 курсової роботи
-- =====================================================
USE ScrapMetalDB;
GO

-- ========== ПАРАМЕТРИ БАЗИ ДАНИХ (таблиця 4.5) ==========
ALTER DATABASE ScrapMetalDB SET RECOVERY SIMPLE;
ALTER DATABASE ScrapMetalDB SET AUTO_CLOSE OFF;
ALTER DATABASE ScrapMetalDB SET AUTO_SHRINK OFF;
ALTER DATABASE ScrapMetalDB SET AUTO_CREATE_STATISTICS ON;
ALTER DATABASE ScrapMetalDB SET AUTO_UPDATE_STATISTICS ON;
ALTER DATABASE ScrapMetalDB SET READ_COMMITTED_SNAPSHOT ON;
GO

PRINT 'Параметри БД налаштовані.';
GO

-- ========== ІНДЕКСИ (таблиця 4.3) ==========

-- Прийоми — пошук за датою та постачальником
CREATE NONCLUSTERED INDEX IX_Receptions_Date ON Receptions (ReceptionDate);
CREATE NONCLUSTERED INDEX IX_Receptions_Supplier ON Receptions (SupplierID);

-- Відвантаження — пошук за датою та покупцем
CREATE NONCLUSTERED INDEX IX_Shipments_Date ON Shipments (ShipmentDate);
CREATE NONCLUSTERED INDEX IX_Shipments_Buyer ON Shipments (BuyerID);

-- Деталі прийому — прискорення JOIN при перегляді позицій
CREATE NONCLUSTERED INDEX IX_ReceptionDetails_Reception ON ReceptionDetails (ReceptionID);

-- Деталі відвантаження — прискорення JOIN при перегляді позицій
CREATE NONCLUSTERED INDEX IX_ShipmentDetails_Shipment ON ShipmentDetails (ShipmentID);

-- Ціни — прискорення отримання актуальної ціни
CREATE NONCLUSTERED INDEX IX_Prices_MetalType ON Prices (MetalTypeID, PriceType);
GO

PRINT 'Індекси створені.';
GO

-- ========== РОЛІ ТА БЕЗПЕКА (таблиці 4.1, 4.2) ==========

-- Створення ролей
CREATE ROLE db_operator;
CREATE ROLE db_accountant;
CREATE ROLE db_director;
GO

-- ---- Директор: перегляд усіх даних + виконання звітних процедур ----
GRANT SELECT ON SCHEMA::dbo TO db_director;
GRANT EXECUTE ON sp_UpdatePrice TO db_director;
GRANT EXECUTE ON sp_SearchReceptions TO db_director;
GO

-- ---- Бухгалтер: перегляд даних + зміна статусу оплати ----
GRANT SELECT ON SCHEMA::dbo TO db_accountant;
GRANT UPDATE ON Receptions (IsPaid) TO db_accountant;
GRANT UPDATE ON Shipments (IsPaid) TO db_accountant;
GRANT EXECUTE ON sp_SearchReceptions TO db_accountant;
GO

-- ---- Оператор: оформлення прийому та відвантаження ----
GRANT SELECT ON MetalCategories TO db_operator;
GRANT SELECT ON MetalTypes TO db_operator;
GRANT SELECT ON Suppliers TO db_operator;
GRANT SELECT ON Buyers TO db_operator;
GRANT SELECT ON Prices TO db_operator;
GRANT SELECT ON Inventory TO db_operator;
GRANT SELECT, INSERT ON Receptions TO db_operator;
GRANT SELECT, INSERT ON ReceptionDetails TO db_operator;
GRANT SELECT, INSERT ON Shipments TO db_operator;
GRANT SELECT, INSERT ON ShipmentDetails TO db_operator;
GRANT SELECT, INSERT, UPDATE ON Suppliers TO db_operator;
GRANT SELECT, INSERT, UPDATE ON Buyers TO db_operator;
GRANT EXECUTE ON sp_CreateReception TO db_operator;
GRANT EXECUTE ON sp_AddReceptionDetail TO db_operator;
GRANT EXECUTE ON sp_CreateShipment TO db_operator;
GRANT EXECUTE ON sp_AddShipmentDetail TO db_operator;
GRANT EXECUTE ON sp_SearchReceptions TO db_operator;

-- Заборона видалення документів оператором
DENY DELETE ON Receptions TO db_operator;
DENY DELETE ON Shipments TO db_operator;

-- Оператор не має доступу до Users та Employees
DENY SELECT ON Users TO db_operator;
DENY SELECT ON Employees TO db_operator;
GO

PRINT 'Ролі та безпека налаштовані.';
GO

-- ========== ПРОЦЕДУРА РЕЗЕРВНОГО КОПІЮВАННЯ (розділ 4.2) ==========

CREATE PROCEDURE sp_BackupDatabase
    @BackupPath NVARCHAR(500) = N'C:\Backup\'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FileName NVARCHAR(1000);
    DECLARE @DateStr NVARCHAR(20);

    SET @DateStr = REPLACE(REPLACE(REPLACE(
        CONVERT(NVARCHAR(19), GETDATE(), 120), '-', ''), ':', ''), ' ', '_');

    SET @FileName = @BackupPath + N'ScrapMetalDB_' + @DateStr + N'.bak';

    BACKUP DATABASE ScrapMetalDB
    TO DISK = @FileName
    WITH FORMAT,
         NAME = N'ScrapMetalDB — повна резервна копія',
         DESCRIPTION = N'Автоматичне резервне копіювання БД ScrapMetalDB';

    PRINT N'Резервну копію створено: ' + @FileName;
END;
GO

PRINT 'Процедуру резервного копіювання створено.';
GO

-- ========== МАТРИЦЯ ДОСТУПУ (таблиця 4.2) ==========
/*
Об'єкт БД               | Адміністратор | Директор | Бухгалтер | Оператор
-------------------------+---------------+----------+-----------+---------
MetalCategories          | S,I,U,D       | S        | S         | S
MetalTypes               | S,I,U,D       | S        | S         | S
Prices                   | S,I,U,D       | S,I,U    | S         | S
Suppliers                | S,I,U,D       | S        | S         | S,I,U
Buyers                   | S,I,U,D       | S        | S         | S,I,U
Employees                | S,I,U,D       | S        | S         | —
Receptions               | S,I,U,D       | S        | S,U       | S,I
ReceptionDetails         | S,I,U,D       | S        | S         | S,I
Shipments                | S,I,U,D       | S        | S,U       | S,I
ShipmentDetails          | S,I,U,D       | S        | S         | S,I
Inventory                | S,I,U,D       | S        | S         | S
Users                    | S,I,U,D       | —        | —         | —
sp_CreateReception       | E             | —        | —         | E
sp_AddReceptionDetail    | E             | —        | —         | E
sp_CreateShipment        | E             | —        | —         | E
sp_AddShipmentDetail     | E             | —        | —         | E
sp_UpdatePrice           | E             | E        | —         | —
sp_SearchReceptions      | E             | E        | E         | E
sp_BackupDatabase        | E             | —        | —         | —
Усі Views                | S             | S        | S         | S
08_reports.sql (звіти)   | E             | E        | E         | —
*/
GO
