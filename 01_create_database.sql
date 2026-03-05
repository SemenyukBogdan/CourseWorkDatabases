-- =====================================================
-- Курсова робота з дисципліни "Бази даних"
-- Тема: "База даних пункту прийому металобрухту"
-- СУБД: Microsoft SQL Server
-- =====================================================

USE master;
GO

IF EXISTS (SELECT name FROM sys.databases WHERE name = N'ScrapMetalDB')
BEGIN
    ALTER DATABASE ScrapMetalDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ScrapMetalDB;
END
GO

CREATE DATABASE ScrapMetalDB;
GO

USE ScrapMetalDB;
GO

PRINT 'База даних ScrapMetalDB створена.';
GO
