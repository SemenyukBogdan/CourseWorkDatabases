-- =====================================================
-- Функції та тригери для БД "Пункт прийому металобрухту"
-- =====================================================
USE ScrapMetalDB;
GO

-- ========== ФУНКЦІЇ ==========

-- 1. Отримання актуальної ціни на метал
CREATE FUNCTION fn_GetCurrentPrice (
    @MetalTypeID INT,
    @PriceType   NVARCHAR(10)
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @Price DECIMAL(10,2);
    SELECT TOP 1 @Price = PricePerKg
    FROM Prices
    WHERE MetalTypeID = @MetalTypeID 
      AND PriceType = @PriceType 
      AND EffectiveTo IS NULL
    ORDER BY EffectiveFrom DESC;
    RETURN ISNULL(@Price, 0);
END;
GO

-- 2. Загальна сума прийомів від конкретного постачальника
CREATE FUNCTION fn_GetSupplierTotal (
    @SupplierID INT
)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Total DECIMAL(12,2);
    SELECT @Total = ISNULL(SUM(TotalAmount), 0)
    FROM Receptions
    WHERE SupplierID = @SupplierID;
    RETURN @Total;
END;
GO

-- 3. Поточний залишок типу металу на складі
CREATE FUNCTION fn_GetStockQuantity (@MetalTypeID INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @Qty DECIMAL(10,2);
    SELECT @Qty = ISNULL(Quantity, 0) FROM Inventory WHERE MetalTypeID = @MetalTypeID;
    RETURN ISNULL(@Qty, 0);
END;
GO

-- ========== ТРИГЕРИ ==========

-- 1. Перерахунок підсумків прийому при зміні позицій
CREATE TRIGGER tr_ReceptionDetails_UpdateTotals
ON ReceptionDetails
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE r
    SET r.TotalWeight = ISNULL(sub.TotalW, 0),
        r.TotalAmount = ISNULL(sub.TotalA, 0)
    FROM Receptions r
    INNER JOIN (
        SELECT ReceptionID, SUM(Weight) AS TotalW, SUM(Amount) AS TotalA
        FROM ReceptionDetails
        WHERE ReceptionID IN (
            SELECT ReceptionID FROM inserted
            UNION
            SELECT ReceptionID FROM deleted
        )
        GROUP BY ReceptionID
    ) sub ON r.ReceptionID = sub.ReceptionID;
END;
GO

-- 2. Перевірка залишків перед відвантаженням
CREATE TRIGGER tr_ShipmentDetails_CheckStock
ON ShipmentDetails
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN Inventory inv ON i.MetalTypeID = inv.MetalTypeID
        WHERE ISNULL(inv.Quantity, 0) < i.Weight
    )
    BEGIN
        RAISERROR(N'Недостатньо металу на складі для відвантаження!', 16, 1);
        RETURN;
    END;

    INSERT INTO ShipmentDetails (ShipmentID, MetalTypeID, Weight, PricePerKg)
    SELECT ShipmentID, MetalTypeID, Weight, PricePerKg FROM inserted;
END;
GO

-- 3. Контроль допустимих значень ролі користувача
CREATE TRIGGER tr_Users_CheckRole
ON Users
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE Role NOT IN (N'Адміністратор', N'Директор', N'Бухгалтер', N'Оператор')
    )
    BEGIN
        RAISERROR(N'Неприпустиме значення ролі користувача!', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;
END;
GO

PRINT 'Функції та тригери створені.';
GO
