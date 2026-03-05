-- =====================================================
-- Звіти (запити) для БД "Пункт прийому металобрухту"
-- Відповідно до таблиці 3.4 курсової роботи
-- =====================================================
USE ScrapMetalDB;
GO

-- ============================================================
-- 1. Оборот за період
--    Зведена інформація: прийоми, відвантаження, прибуток, маржа
-- ============================================================
DECLARE @DateFrom DATE = '20240901', @DateTo DATE = '20241031';

SELECT
    (SELECT ISNULL(SUM(TotalAmount), 0) FROM Receptions
     WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo) AS [Закупки, грн],

    (SELECT ISNULL(SUM(TotalWeight), 0) FROM Receptions
     WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo) AS [Прийнято, кг],

    (SELECT ISNULL(SUM(TotalAmount), 0) FROM Shipments
     WHERE CAST(ShipmentDate AS DATE) BETWEEN @DateFrom AND @DateTo) AS [Продажі, грн],

    (SELECT ISNULL(SUM(TotalWeight), 0) FROM Shipments
     WHERE CAST(ShipmentDate AS DATE) BETWEEN @DateFrom AND @DateTo) AS [Відвантажено, кг],

    ISNULL((SELECT SUM(TotalAmount) FROM Shipments
            WHERE CAST(ShipmentDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0)
  - ISNULL((SELECT SUM(TotalAmount) FROM Receptions
            WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0)
        AS [Прибуток, грн],

    CASE 
        WHEN ISNULL((SELECT SUM(TotalAmount) FROM Receptions
              WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0) = 0 THEN 0
        ELSE ROUND(
            (ISNULL((SELECT SUM(TotalAmount) FROM Shipments
                     WHERE CAST(ShipmentDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0)
           - ISNULL((SELECT SUM(TotalAmount) FROM Receptions
                     WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0))
           / NULLIF((SELECT SUM(TotalAmount) FROM Receptions
                     WHERE CAST(ReceptionDate AS DATE) BETWEEN @DateFrom AND @DateTo), 0) * 100, 2)
    END AS [Маржа, %];
GO

-- ============================================================
-- 2. Деталізація прийомів
--    Детальний перелік позицій прийому за період
-- ============================================================
SELECT 
    r.ReceptionID AS [№ прийому],
    CONVERT(VARCHAR(10), r.ReceptionDate, 104) AS [Дата],
    s.FullName AS [Постачальник],
    mt.MetalName AS [Тип металу],
    mc.CategoryName AS [Категорія],
    rd.Weight AS [Вага, кг],
    rd.PricePerKg AS [Ціна/кг, грн],
    rd.Amount AS [Сума, грн],
    CASE WHEN r.IsPaid = 1 THEN N'Так' ELSE N'Ні' END AS [Оплачено]
FROM ReceptionDetails rd
    JOIN Receptions r ON rd.ReceptionID = r.ReceptionID
    JOIN Suppliers s ON r.SupplierID = s.SupplierID
    JOIN MetalTypes mt ON rd.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID
WHERE r.ReceptionDate BETWEEN '20240901' AND '20241031 23:59:59'
ORDER BY r.ReceptionDate, r.ReceptionID;
GO

-- ============================================================
-- 3. Залишки на складі
--    Поточні залишки по кожному типу металу
-- ============================================================
SELECT 
    mc.CategoryName AS [Категорія],
    mt.MetalName AS [Тип металу],
    mt.MetalCode AS [Код],
    i.Quantity AS [Залишок, кг],
    dbo.fn_GetCurrentPrice(mt.MetalTypeID, N'Закупка') AS [Ціна закупки, грн/кг],
    dbo.fn_GetCurrentPrice(mt.MetalTypeID, N'Продаж')  AS [Ціна продажу, грн/кг],
    ROUND(i.Quantity * dbo.fn_GetCurrentPrice(mt.MetalTypeID, N'Продаж'), 2) AS [Вартість на складі, грн]
FROM Inventory i
    JOIN MetalTypes mt ON i.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID
WHERE i.Quantity > 0
ORDER BY mc.CategoryName, mt.MetalName;
GO

-- ============================================================
-- 4. Прибутковість по категоріях
--    Прибуток (продажі − закупки) у розрізі категорій металу
-- ============================================================
SELECT
    mc.CategoryName AS [Категорія],
    ISNULL(SUM(sd.Amount), 0) AS [Продажі, грн],
    ISNULL((
        SELECT SUM(rd2.Amount)
        FROM ReceptionDetails rd2
            JOIN MetalTypes mt2 ON rd2.MetalTypeID = mt2.MetalTypeID
        WHERE mt2.CategoryID = mc.CategoryID
    ), 0) AS [Закупки, грн],
    ISNULL(SUM(sd.Amount), 0)
  - ISNULL((
        SELECT SUM(rd2.Amount)
        FROM ReceptionDetails rd2
            JOIN MetalTypes mt2 ON rd2.MetalTypeID = mt2.MetalTypeID
        WHERE mt2.CategoryID = mc.CategoryID
    ), 0) AS [Прибуток, грн]
FROM ShipmentDetails sd
    JOIN MetalTypes mt ON sd.MetalTypeID = mt.MetalTypeID
    JOIN MetalCategories mc ON mt.CategoryID = mc.CategoryID
GROUP BY mc.CategoryID, mc.CategoryName
ORDER BY [Прибуток, грн] DESC;
GO

-- ============================================================
-- 5. Статистика постачальників
--    Кількість прийомів, загальна вага та сума по постачальниках
-- ============================================================
SELECT 
    s.FullName AS [Постачальник],
    s.SupplierType AS [Тип],
    s.Phone AS [Телефон],
    COUNT(r.ReceptionID) AS [К-сть прийомів],
    ISNULL(SUM(r.TotalWeight), 0) AS [Всього, кг],
    ISNULL(SUM(r.TotalAmount), 0) AS [Всього, грн],
    dbo.fn_GetSupplierTotal(s.SupplierID) AS [Сума (функція), грн]
FROM Suppliers s
    LEFT JOIN Receptions r ON s.SupplierID = r.SupplierID
GROUP BY s.SupplierID, s.FullName, s.SupplierType, s.Phone
ORDER BY [Всього, грн] DESC;
GO

-- ============================================================
-- 6. Неоплачені документи
--    Прийоми та відвантаження зі статусом IsPaid = 0
-- ============================================================
SELECT
    N'Прийом' AS [Тип документа],
    r.ReceptionID AS [№],
    CONVERT(VARCHAR(10), r.ReceptionDate, 104) AS [Дата],
    s.FullName AS [Контрагент],
    r.TotalAmount AS [Сума, грн],
    DATEDIFF(DAY, r.ReceptionDate, GETDATE()) AS [Днів прострочення]
FROM Receptions r
    JOIN Suppliers s ON r.SupplierID = s.SupplierID
WHERE r.IsPaid = 0

UNION ALL

SELECT
    N'Відвантаження' AS [Тип документа],
    sh.ShipmentID AS [№],
    CONVERT(VARCHAR(10), sh.ShipmentDate, 104) AS [Дата],
    b.CompanyName AS [Контрагент],
    sh.TotalAmount AS [Сума, грн],
    DATEDIFF(DAY, sh.ShipmentDate, GETDATE()) AS [Днів прострочення]
FROM Shipments sh
    JOIN Buyers b ON sh.BuyerID = b.BuyerID
WHERE sh.IsPaid = 0

ORDER BY [Тип документа], [Дата];
GO

-- ============================================================
-- 7. Динаміка цін
--    Історія зміни цін для визначеного типу металу
-- ============================================================
DECLARE @MetalTypeID INT = 1; -- Мідь електротехнічна (приклад)

SELECT
    mt.MetalName AS [Тип металу],
    p.PriceType AS [Тип ціни],
    p.PricePerKg AS [Ціна, грн/кг],
    CONVERT(VARCHAR(10), p.EffectiveFrom, 104) AS [Діє з],
    ISNULL(CONVERT(VARCHAR(10), p.EffectiveTo, 104), N'—') AS [Діє до],
    CASE WHEN p.EffectiveTo IS NULL THEN N'Актуальна' ELSE N'Архівна' END AS [Статус]
FROM Prices p
    JOIN MetalTypes mt ON p.MetalTypeID = mt.MetalTypeID
WHERE p.MetalTypeID = @MetalTypeID
ORDER BY p.PriceType, p.EffectiveFrom;
GO

PRINT 'Звіти виконані.';
GO
