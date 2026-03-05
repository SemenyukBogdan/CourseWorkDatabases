-- =====================================================
-- Представлення (Views) для БД "Пункт прийому металобрухту"
-- =====================================================
USE ScrapMetalDB;
GO

-- 1. Зведена інформація про прийоми
CREATE VIEW vw_Receptions AS
SELECT 
    r.ReceptionID,
    r.ReceptionDate,
    s.FullName AS SupplierName,
    s.SupplierType,
    e.LastName + ' ' + e.FirstName AS EmployeeName,
    r.TotalWeight,
    r.TotalAmount,
    CASE WHEN r.IsPaid = 1 THEN N'Оплачено' ELSE N'Не оплачено' END AS PaymentStatus
FROM Receptions r
    JOIN Suppliers s ON r.SupplierID = s.SupplierID
    JOIN Employees e ON r.EmployeeID = e.EmployeeID;
GO

-- 2. Деталі прийому з назвами металів
CREATE VIEW vw_ReceptionDetails AS
SELECT 
    rd.DetailID,
    r.ReceptionDate,
    s.FullName AS SupplierName,
    mc.CategoryName,
    mt.MetalName,
    rd.Weight,
    rd.PricePerKg,
    rd.Amount
FROM ReceptionDetails rd
    JOIN Receptions r ON rd.ReceptionID = r.ReceptionID
    JOIN Suppliers s ON r.SupplierID = s.SupplierID
    JOIN MetalTypes mt ON rd.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID;
GO

-- 3. Зведена інформація про відвантаження
CREATE VIEW vw_Shipments AS
SELECT 
    sh.ShipmentID,
    sh.ShipmentDate,
    b.CompanyName AS BuyerName,
    e.LastName + ' ' + e.FirstName AS EmployeeName,
    sh.TotalWeight,
    sh.TotalAmount,
    CASE WHEN sh.IsPaid = 1 THEN N'Оплачено' ELSE N'Не оплачено' END AS PaymentStatus
FROM Shipments sh
    JOIN Buyers b ON sh.BuyerID = b.BuyerID
    JOIN Employees e ON sh.EmployeeID = e.EmployeeID;
GO

-- 4. Залишки на складі
CREATE VIEW vw_Inventory AS
SELECT 
    mc.CategoryName,
    mt.MetalName,
    mt.MetalCode,
    i.Quantity,
    p.PricePerKg AS CurrentBuyPrice
FROM Inventory i
    JOIN MetalTypes mt ON i.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID
    LEFT JOIN Prices p ON mt.MetalTypeID = p.MetalTypeID 
        AND p.PriceType = N'Закупка' 
        AND p.EffectiveTo IS NULL;
GO

-- 5. Актуальний прайс-лист
CREATE VIEW vw_CurrentPrices AS
SELECT 
    mt.MetalName,
    mt.MetalCode,
    mc.CategoryName,
    p.PricePerKg,
    p.PriceType,
    p.EffectiveFrom
FROM Prices p
    JOIN MetalTypes mt ON p.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID
WHERE p.EffectiveTo IS NULL;
GO

-- 6. Статистика по постачальниках
CREATE VIEW vw_SupplierStats AS
SELECT 
    s.SupplierID,
    s.FullName,
    s.SupplierType,
    COUNT(r.ReceptionID) AS TotalReceptions,
    ISNULL(SUM(r.TotalWeight), 0) AS TotalWeight,
    ISNULL(SUM(r.TotalAmount), 0) AS TotalAmount
FROM Suppliers s
    LEFT JOIN Receptions r ON s.SupplierID = r.SupplierID
GROUP BY s.SupplierID, s.FullName, s.SupplierType;
GO

PRINT 'Представлення створені.';
GO
