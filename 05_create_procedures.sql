-- =====================================================
-- Збережені процедури для БД "Пункт прийому металобрухту"
-- =====================================================
USE ScrapMetalDB;
GO

-- 1. Оформлення нового прийому металобрухту
CREATE PROCEDURE sp_CreateReception
    @SupplierID  INT,
    @EmployeeID  INT,
    @Notes       NVARCHAR(500) = NULL,
    @ReceptionID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    
    INSERT INTO Receptions (SupplierID, EmployeeID, Notes)
    VALUES (@SupplierID, @EmployeeID, @Notes);
    
    SET @ReceptionID = SCOPE_IDENTITY();
    
    PRINT N'Прийом №' + CAST(@ReceptionID AS NVARCHAR) + N' створено.';
END;
GO

-- 2. Додавання рядка в деталі прийому + оновлення складу
CREATE PROCEDURE sp_AddReceptionDetail
    @ReceptionID INT,
    @MetalTypeID INT,
    @Weight      DECIMAL(10,2),
    @PricePerKg  DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Додаємо деталь
        INSERT INTO ReceptionDetails (ReceptionID, MetalTypeID, Weight, PricePerKg)
        VALUES (@ReceptionID, @MetalTypeID, @Weight, @PricePerKg);

        -- Оновлюємо підсумки
        UPDATE Receptions
        SET TotalWeight = (SELECT ISNULL(SUM(Weight), 0) FROM ReceptionDetails WHERE ReceptionID = @ReceptionID),
            TotalAmount = (SELECT ISNULL(SUM(Amount), 0) FROM ReceptionDetails WHERE ReceptionID = @ReceptionID)
        WHERE ReceptionID = @ReceptionID;

        -- Оновлюємо склад
        IF EXISTS (SELECT 1 FROM Inventory WHERE MetalTypeID = @MetalTypeID)
            UPDATE Inventory SET Quantity = Quantity + @Weight WHERE MetalTypeID = @MetalTypeID;
        ELSE
            INSERT INTO Inventory (MetalTypeID, Quantity) VALUES (@MetalTypeID, @Weight);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 3. Оформлення відвантаження
CREATE PROCEDURE sp_CreateShipment
    @BuyerID    INT,
    @EmployeeID INT,
    @Notes      NVARCHAR(500) = NULL,
    @ShipmentID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    
    INSERT INTO Shipments (BuyerID, EmployeeID, Notes)
    VALUES (@BuyerID, @EmployeeID, @Notes);
    
    SET @ShipmentID = SCOPE_IDENTITY();
    
    PRINT N'Відвантаження №' + CAST(@ShipmentID AS NVARCHAR) + N' створено.';
END;
GO

-- 4. Додавання рядка в деталі відвантаження + списання зі складу
CREATE PROCEDURE sp_AddShipmentDetail
    @ShipmentID  INT,
    @MetalTypeID INT,
    @Weight      DECIMAL(10,2),
    @PricePerKg  DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Перевіряємо наявність
        DECLARE @CurrentQty DECIMAL(10,2);
        DECLARE @QtyStr NVARCHAR(20);
        SELECT @CurrentQty = ISNULL(Quantity, 0) FROM Inventory WHERE MetalTypeID = @MetalTypeID;
        SET @QtyStr = CAST(@CurrentQty AS NVARCHAR(20));

        IF @CurrentQty < @Weight
        BEGIN
            RAISERROR(N'Недостатньо металу на складі. Доступно: %s кг', 16, 1, @QtyStr);
            RETURN;
        END;

        -- Додаємо деталь
        INSERT INTO ShipmentDetails (ShipmentID, MetalTypeID, Weight, PricePerKg)
        VALUES (@ShipmentID, @MetalTypeID, @Weight, @PricePerKg);

        -- Оновлюємо підсумки
        UPDATE Shipments
        SET TotalWeight = (SELECT ISNULL(SUM(Weight), 0) FROM ShipmentDetails WHERE ShipmentID = @ShipmentID),
            TotalAmount = (SELECT ISNULL(SUM(Amount), 0) FROM ShipmentDetails WHERE ShipmentID = @ShipmentID)
        WHERE ShipmentID = @ShipmentID;

        -- Списуємо зі складу
        UPDATE Inventory SET Quantity = Quantity - @Weight WHERE MetalTypeID = @MetalTypeID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 5. Пошук прийомів за датами
CREATE PROCEDURE sp_SearchReceptions
    @DateFrom DATE = NULL,
    @DateTo   DATE = NULL,
    @SupplierName NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    SELECT 
        r.ReceptionID,
        r.ReceptionDate,
        s.FullName AS SupplierName,
        r.TotalWeight,
        r.TotalAmount,
        CASE WHEN r.IsPaid = 1 THEN N'Так' ELSE N'Ні' END AS IsPaid
    FROM Receptions r
        JOIN Suppliers s ON r.SupplierID = s.SupplierID
    WHERE (@DateFrom IS NULL OR CAST(r.ReceptionDate AS DATE) >= @DateFrom)
      AND (@DateTo IS NULL OR CAST(r.ReceptionDate AS DATE) <= @DateTo)
      AND (@SupplierName IS NULL OR s.FullName LIKE '%' + @SupplierName + '%')
    ORDER BY r.ReceptionDate DESC;
END;
GO

-- 6. Оновлення ціни в прайсі
CREATE PROCEDURE sp_UpdatePrice
    @MetalTypeID INT,
    @NewPrice    DECIMAL(10,2),
    @PriceType   NVARCHAR(10) = N'Закупка'
AS
BEGIN
    SET NOCOUNT ON;

    -- Закриваємо стару ціну
    UPDATE Prices
    SET EffectiveTo = GETDATE()
    WHERE MetalTypeID = @MetalTypeID 
      AND PriceType = @PriceType 
      AND EffectiveTo IS NULL;

    -- Вставляємо нову
    INSERT INTO Prices (MetalTypeID, PricePerKg, PriceType, EffectiveFrom)
    VALUES (@MetalTypeID, @NewPrice, @PriceType, GETDATE());

    PRINT N'Ціну оновлено.';
END;
GO

PRINT 'Збережені процедури створені.';
GO
