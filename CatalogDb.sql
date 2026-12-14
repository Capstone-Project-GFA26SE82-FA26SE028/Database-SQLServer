-- WARNING: Running this script deletes CatalogDb and all its existing data.
USE master;
GO

IF DB_ID(N'CatalogDb') IS NOT NULL
BEGIN
    ALTER DATABASE CatalogDb
        SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

    DROP DATABASE CatalogDb;
END;
GO

CREATE DATABASE CatalogDb COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE CatalogDb;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.Category
(
    CategoryId   uniqueidentifier NOT NULL,
    CategoryCode varchar(50)      NOT NULL,
    CategoryName nvarchar(255)    NOT NULL,
    IsActive     bit              NOT NULL,
    RestaurantId uniqueidentifier NULL,
    CreatedAt    datetime2        NOT NULL CONSTRAINT DF_Category_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Category PRIMARY KEY (CategoryId)
);
CREATE NONCLUSTERED INDEX IX_Category_RestaurantIsolation
    ON dbo.Category(RestaurantId);
GO

CREATE TABLE dbo.Item
(
    ItemId                 uniqueidentifier NOT NULL,
    CategoryId             uniqueidentifier NOT NULL,
    ItemCode               varchar(50)      NOT NULL,
    ItemName               nvarchar(255)    NOT NULL,
    Description            nvarchar(max)    NULL,
    ImageUrl               nvarchar(max)    NULL,
    Availability           varchar(50)      NOT NULL,
    PreparationTimeMinutes int              NULL,
    KitchenStationRef      uniqueidentifier NULL,
    Version                rowversion       NOT NULL,
    RestaurantRef          uniqueidentifier NULL,
    CreatedAt              datetime2        NOT NULL CONSTRAINT DF_Item_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Item PRIMARY KEY (ItemId),
    CONSTRAINT FK_Item_Category FOREIGN KEY (CategoryId)
        REFERENCES dbo.Category(CategoryId)
);
CREATE NONCLUSTERED INDEX IX_Item_RestaurantIsolation
    ON dbo.Item(RestaurantRef);
CREATE NONCLUSTERED INDEX IX_Item_RestaurantRef
    ON dbo.Item(RestaurantRef);
GO

CREATE TABLE dbo.Price
(
    PriceId       uniqueidentifier NOT NULL,
    ItemId        uniqueidentifier NOT NULL,
    Channel       varchar(50)      NOT NULL,
    Amount        decimal(18, 2)   NOT NULL,
    EffectiveFrom datetime         NOT NULL,
    EffectiveTo   datetime         NULL,
    DailyStart    time(0)          NULL,
    DailyEnd      time(0)          NULL,
    RestaurantId  uniqueidentifier NULL,

    CONSTRAINT PK_Price PRIMARY KEY (PriceId),
    CONSTRAINT FK_Price_Item FOREIGN KEY (ItemId)
        REFERENCES dbo.Item(ItemId)
);
CREATE NONCLUSTERED INDEX IX_Price_RestaurantIsolation
    ON dbo.Price(RestaurantId);
GO

CREATE TABLE dbo.OptionGroup
(
    OptionGroupId   uniqueidentifier NOT NULL,
    OptionGroupName nvarchar(255)    NOT NULL,
    RestaurantId    uniqueidentifier NULL,
    CreatedAt       datetime2        NOT NULL CONSTRAINT DF_OptionGroup_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_OptionGroup PRIMARY KEY (OptionGroupId)
);
CREATE NONCLUSTERED INDEX IX_OptionGroup_RestaurantIsolation
    ON dbo.OptionGroup(RestaurantId);
GO

CREATE TABLE dbo.[Option]
(
    OptionId      uniqueidentifier NOT NULL,
    OptionGroupId uniqueidentifier NOT NULL,
    OptionName    nvarchar(255)    NOT NULL,
    ExtraPrice    decimal(18, 2)   NOT NULL,
    Availability  varchar(50)      NOT NULL,
    RestaurantId  uniqueidentifier NULL,
    CreatedAt     datetime2        NOT NULL CONSTRAINT DF_Option_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Option PRIMARY KEY (OptionId),
    CONSTRAINT FK_Option_OptionGroup FOREIGN KEY (OptionGroupId)
        REFERENCES dbo.OptionGroup(OptionGroupId)
);
CREATE NONCLUSTERED INDEX IX_Option_RestaurantIsolation
    ON dbo.[Option](RestaurantId);
GO

CREATE TABLE dbo.ItemOptionGroup
(
    ItemId        uniqueidentifier NOT NULL,
    OptionGroupId uniqueidentifier NOT NULL,
    MinSelection  int              NOT NULL,
    MaxSelection  int              NOT NULL,
    RestaurantId  uniqueidentifier NULL,

    CONSTRAINT PK_ItemOptionGroup PRIMARY KEY (ItemId, OptionGroupId),
    CONSTRAINT FK_ItemOptionGroup_Item FOREIGN KEY (ItemId)
        REFERENCES dbo.Item(ItemId),
    CONSTRAINT FK_ItemOptionGroup_OptionGroup FOREIGN KEY (OptionGroupId)
        REFERENCES dbo.OptionGroup(OptionGroupId)
);
CREATE NONCLUSTERED INDEX IX_ItemOptionGroup_RestaurantIsolation
    ON dbo.ItemOptionGroup(RestaurantId);
GO

CREATE TABLE dbo.RecipeVersion
(
    RecipeVersionId uniqueidentifier NOT NULL,
    ItemId          uniqueidentifier NULL,
    OptionId        uniqueidentifier NULL,
    Version         int              NOT NULL,
    EffectiveFrom   datetime         NOT NULL,
    EffectiveTo     datetime         NULL,
    Instructions    nvarchar(max)    NULL,
    RestaurantId    uniqueidentifier NULL,

    CONSTRAINT PK_RecipeVersion PRIMARY KEY (RecipeVersionId),
    CONSTRAINT FK_RecipeVersion_Item FOREIGN KEY (ItemId)
        REFERENCES dbo.Item(ItemId),
    CONSTRAINT FK_RecipeVersion_Option FOREIGN KEY (OptionId)
        REFERENCES dbo.[Option](OptionId)
);
CREATE NONCLUSTERED INDEX IX_RecipeVersion_RestaurantIsolation
    ON dbo.RecipeVersion(RestaurantId);
GO

CREATE TABLE dbo.RecipeIngredient
(
    RecipeIngredientId       uniqueidentifier NOT NULL,
    RecipeVersionId          uniqueidentifier NOT NULL,
    IngredientRef            uniqueidentifier NOT NULL,
    UnitRef                  uniqueidentifier NOT NULL,
    Quantity                 decimal(18, 6)   NOT NULL,
    BaseQuantitySnapshot     decimal(18, 6)   NOT NULL,
    ConversionFactorSnapshot decimal(18, 6)   NOT NULL,
    RestaurantId             uniqueidentifier NULL,

    CONSTRAINT PK_RecipeIngredient PRIMARY KEY (RecipeIngredientId),
    CONSTRAINT FK_RecipeIngredient_RecipeVersion FOREIGN KEY (RecipeVersionId)
        REFERENCES dbo.RecipeVersion(RecipeVersionId)
);
CREATE NONCLUSTERED INDEX IX_RecipeIngredient_RestaurantIsolation
    ON dbo.RecipeIngredient(RestaurantId);
GO

CREATE TABLE dbo.RecipeMedia
(
    RecipeMediaId   uniqueidentifier NOT NULL,
    RecipeVersionId uniqueidentifier NOT NULL,
    MediaType       varchar(50)      NOT NULL,
    Url             nvarchar(max)    NOT NULL,
    DisplayOrder    int              NOT NULL,
    RestaurantId    uniqueidentifier NULL,

    CONSTRAINT PK_RecipeMedia PRIMARY KEY (RecipeMediaId),
    CONSTRAINT FK_RecipeMedia_RecipeVersion FOREIGN KEY (RecipeVersionId)
        REFERENCES dbo.RecipeVersion(RecipeVersionId)
);
CREATE NONCLUSTERED INDEX IX_RecipeMedia_RestaurantIsolation
    ON dbo.RecipeMedia(RestaurantId);
GO
