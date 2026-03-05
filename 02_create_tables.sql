-- =====================================================
-- Створення таблиць БД "Пункт прийому металобрухту"
-- =====================================================
USE ScrapMetalDB;
GO

-- 1. Категорії металу
CREATE TABLE MetalCategories (
    CategoryID   INT IDENTITY(1,1) PRIMARY KEY,
    CategoryName NVARCHAR(100) NOT NULL UNIQUE,
    Description  NVARCHAR(300) NULL
);
GO

-- 2. Типи металу
CREATE TABLE MetalTypes (
    MetalTypeID  INT IDENTITY(1,1) PRIMARY KEY,
    CategoryID   INT NOT NULL,
    MetalName    NVARCHAR(100) NOT NULL,
    MetalCode    NVARCHAR(20) NOT NULL UNIQUE,
    CONSTRAINT FK_MetalTypes_Category FOREIGN KEY (CategoryID)
        REFERENCES MetalCategories(CategoryID)
);
GO

-- 3. Працівники
CREATE TABLE Employees (
    EmployeeID  INT IDENTITY(1,1) PRIMARY KEY,
    LastName    NVARCHAR(100) NOT NULL,
    FirstName   NVARCHAR(100) NOT NULL,
    MiddleName  NVARCHAR(100) NULL,
    Position    NVARCHAR(100) NOT NULL,
    Phone       NVARCHAR(20) NULL,
    HireDate    DATE NOT NULL DEFAULT GETDATE(),
    IsActive    BIT NOT NULL DEFAULT 1
);
GO

-- 4. Постачальники (хто здає металобрухт)
CREATE TABLE Suppliers (
    SupplierID   INT IDENTITY(1,1) PRIMARY KEY,
    SupplierType NVARCHAR(20) NOT NULL DEFAULT N'Фізична',
    FullName     NVARCHAR(200) NOT NULL,
    Phone        NVARCHAR(20) NULL,
    Address      NVARCHAR(300) NULL,
    PassportOrEDRPOU NVARCHAR(30) NULL,
    CONSTRAINT CHK_Suppliers_Type CHECK (SupplierType IN (N'Фізична', N'Юридична'))
);
GO

-- 5. Покупці
CREATE TABLE Buyers (
    BuyerID       INT IDENTITY(1,1) PRIMARY KEY,
    CompanyName   NVARCHAR(200) NOT NULL,
    ContactPerson NVARCHAR(200) NULL,
    Phone         NVARCHAR(20) NULL,
    Address       NVARCHAR(300) NULL
);
GO

-- 6. Прайс-лист
CREATE TABLE Prices (
    PriceID      INT IDENTITY(1,1) PRIMARY KEY,
    MetalTypeID  INT NOT NULL,
    PricePerKg   DECIMAL(10,2) NOT NULL,
    PriceType    NVARCHAR(10) NOT NULL DEFAULT N'Закупка',
    EffectiveFrom DATE NOT NULL,
    EffectiveTo  DATE NULL,
    CONSTRAINT FK_Prices_MetalType FOREIGN KEY (MetalTypeID)
        REFERENCES MetalTypes(MetalTypeID),
    CONSTRAINT CHK_Prices_Type CHECK (PriceType IN (N'Закупка', N'Продаж')),
    CONSTRAINT CHK_Prices_Positive CHECK (PricePerKg > 0)
);
GO

-- 7. Прийом металобрухту (документ)
CREATE TABLE Receptions (
    ReceptionID   INT IDENTITY(1,1) PRIMARY KEY,
    ReceptionDate DATETIME NOT NULL DEFAULT GETDATE(),
    SupplierID    INT NOT NULL,
    EmployeeID    INT NOT NULL,
    TotalWeight   DECIMAL(10,2) NOT NULL DEFAULT 0,
    TotalAmount   DECIMAL(12,2) NOT NULL DEFAULT 0,
    IsPaid        BIT NOT NULL DEFAULT 0,
    Notes         NVARCHAR(500) NULL,
    CONSTRAINT FK_Receptions_Supplier FOREIGN KEY (SupplierID)
        REFERENCES Suppliers(SupplierID),
    CONSTRAINT FK_Receptions_Employee FOREIGN KEY (EmployeeID)
        REFERENCES Employees(EmployeeID)
);
GO

-- 8. Деталі прийому
CREATE TABLE ReceptionDetails (
    DetailID    INT IDENTITY(1,1) PRIMARY KEY,
    ReceptionID INT NOT NULL,
    MetalTypeID INT NOT NULL,
    Weight      DECIMAL(10,2) NOT NULL,
    PricePerKg  DECIMAL(10,2) NOT NULL,
    Amount      AS (Weight * PricePerKg) PERSISTED,
    CONSTRAINT FK_RD_Reception FOREIGN KEY (ReceptionID)
        REFERENCES Receptions(ReceptionID) ON DELETE CASCADE,
    CONSTRAINT FK_RD_MetalType FOREIGN KEY (MetalTypeID)
        REFERENCES MetalTypes(MetalTypeID),
    CONSTRAINT CHK_RD_Weight CHECK (Weight > 0),
    CONSTRAINT CHK_RD_Price CHECK (PricePerKg > 0)
);
GO

-- 9. Відвантаження (продаж)
CREATE TABLE Shipments (
    ShipmentID   INT IDENTITY(1,1) PRIMARY KEY,
    ShipmentDate DATETIME NOT NULL DEFAULT GETDATE(),
    BuyerID      INT NOT NULL,
    EmployeeID   INT NOT NULL,
    TotalWeight  DECIMAL(10,2) NOT NULL DEFAULT 0,
    TotalAmount  DECIMAL(12,2) NOT NULL DEFAULT 0,
    IsPaid       BIT NOT NULL DEFAULT 0,
    Notes        NVARCHAR(500) NULL,
    CONSTRAINT FK_Shipments_Buyer FOREIGN KEY (BuyerID)
        REFERENCES Buyers(BuyerID),
    CONSTRAINT FK_Shipments_Employee FOREIGN KEY (EmployeeID)
        REFERENCES Employees(EmployeeID)
);
GO

-- 10. Деталі відвантаження
CREATE TABLE ShipmentDetails (
    DetailID    INT IDENTITY(1,1) PRIMARY KEY,
    ShipmentID  INT NOT NULL,
    MetalTypeID INT NOT NULL,
    Weight      DECIMAL(10,2) NOT NULL,
    PricePerKg  DECIMAL(10,2) NOT NULL,
    Amount      AS (Weight * PricePerKg) PERSISTED,
    CONSTRAINT FK_SD_Shipment FOREIGN KEY (ShipmentID)
        REFERENCES Shipments(ShipmentID) ON DELETE CASCADE,
    CONSTRAINT FK_SD_MetalType FOREIGN KEY (MetalTypeID)
        REFERENCES MetalTypes(MetalTypeID),
    CONSTRAINT CHK_SD_Weight CHECK (Weight > 0),
    CONSTRAINT CHK_SD_Price CHECK (PricePerKg > 0)
);
GO

-- 11. Склад (залишки)
CREATE TABLE Inventory (
    InventoryID INT IDENTITY(1,1) PRIMARY KEY,
    MetalTypeID INT NOT NULL UNIQUE,
    Quantity    DECIMAL(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT FK_Inventory_MetalType FOREIGN KEY (MetalTypeID)
        REFERENCES MetalTypes(MetalTypeID),
    CONSTRAINT CHK_Inventory_Qty CHECK (Quantity >= 0)
);
GO

-- 12. Користувачі системи
CREATE TABLE Users (
    UserID       INT IDENTITY(1,1) PRIMARY KEY,
    Username     NVARCHAR(50) NOT NULL UNIQUE,
    PasswordHash NVARCHAR(256) NOT NULL,
    Role         NVARCHAR(30) NOT NULL DEFAULT N'Оператор',
    EmployeeID   INT NULL,
    IsActive     BIT NOT NULL DEFAULT 1,
    CONSTRAINT FK_Users_Employee FOREIGN KEY (EmployeeID)
        REFERENCES Employees(EmployeeID),
    CONSTRAINT CHK_Users_Role CHECK (Role IN (N'Адміністратор', N'Директор', N'Бухгалтер', N'Оператор'))
);
GO

PRINT 'Таблиці створені.';
GO
