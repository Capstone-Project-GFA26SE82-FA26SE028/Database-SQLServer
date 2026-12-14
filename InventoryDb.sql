-- WARNING: Running this script deletes InventoryDb and all its existing data.
USE master;
GO

IF DB_ID(N'InventoryDb') IS NOT NULL
BEGIN
    ALTER DATABASE InventoryDb
        SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

    DROP DATABASE InventoryDb;
END;
GO

CREATE DATABASE InventoryDb COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE InventoryDb;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.Unit
(
    UnitId       uniqueidentifier NOT NULL,
    Code         varchar(50)      NOT NULL,
    Name         nvarchar(100)    NOT NULL,
    RestaurantId uniqueidentifier NULL,
    CreatedAt    datetime2        NOT NULL CONSTRAINT DF_Unit_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Unit PRIMARY KEY (UnitId)
);
CREATE NONCLUSTERED INDEX IX_Unit_RestaurantIsolation
    ON dbo.Unit(RestaurantId);
CREATE UNIQUE NONCLUSTERED INDEX UQ_Unit_Code
    ON dbo.Unit(RestaurantId, Code);
GO

CREATE TABLE dbo.Ingredient
(
    IngredientId      uniqueidentifier NOT NULL,
    IngredientCode    varchar(50)      NOT NULL,
    IngredientName    nvarchar(255)    NOT NULL,
    BaseUnit          varchar(50)      NOT NULL,
    StockQuantity     decimal(18, 6)   NOT NULL,
    LowStockThreshold decimal(18, 6)   NOT NULL,
    StockVersion      rowversion       NOT NULL,
    IsActive          bit              NOT NULL,
    RestaurantId      uniqueidentifier NULL,
    CreatedAt         datetime2        NOT NULL CONSTRAINT DF_Ingredient_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Ingredient PRIMARY KEY (IngredientId)
);
CREATE NONCLUSTERED INDEX IX_Ingredient_RestaurantIsolation
    ON dbo.Ingredient(RestaurantId);
GO

CREATE TABLE dbo.IngredientUnit
(
    IngredientId     uniqueidentifier NOT NULL,
    UnitId           uniqueidentifier NOT NULL,
    ConversionFactor decimal(18, 6)   NOT NULL,
    RestaurantId     uniqueidentifier NULL,

    CONSTRAINT PK_IngredientUnit PRIMARY KEY (IngredientId, UnitId),
    CONSTRAINT FK_IngredientUnit_Ingredient FOREIGN KEY (IngredientId)
        REFERENCES dbo.Ingredient(IngredientId),
    CONSTRAINT FK_IngredientUnit_Unit FOREIGN KEY (UnitId)
        REFERENCES dbo.Unit(UnitId),
    CONSTRAINT CK_IngredientUnit_Factor CHECK (ConversionFactor > 0)
);
CREATE NONCLUSTERED INDEX IX_IngredientUnit_RestaurantIsolation
    ON dbo.IngredientUnit(RestaurantId);
GO

CREATE TABLE dbo.GoodsReceipt
(
    GoodsReceiptId uniqueidentifier NOT NULL,
    ReceiptCode    varchar(50)      NOT NULL,
    Status         varchar(50)      NOT NULL,
    CreatedByRef   uniqueidentifier NOT NULL,
    CreatedAt      datetime         NOT NULL,
    ConfirmAt      datetime         NULL,
    Note           nvarchar(max)    NULL,
    RestaurantId   uniqueidentifier NULL,

    CONSTRAINT PK_GoodsReceipt PRIMARY KEY (GoodsReceiptId)
);
CREATE NONCLUSTERED INDEX IX_GoodsReceipt_RestaurantIsolation
    ON dbo.GoodsReceipt(RestaurantId);
GO

CREATE TABLE dbo.GoodsReceiptItem
(
    GoodsReceiptItemId       uniqueidentifier NOT NULL,
    GoodsReceiptId           uniqueidentifier NOT NULL,
    IngredientId             uniqueidentifier NOT NULL,
    ReceivedQuantity         decimal(18, 6)   NOT NULL,
    ExpiryDate               date             NULL,
    InputUnitId              uniqueidentifier NULL,
    InputQuantity            decimal(18, 6)   NULL,
    ConversionFactorSnapshot decimal(18, 6)   NULL,
    PurchaseAmount           decimal(18, 2)   NULL,
    RestaurantId             uniqueidentifier NULL,

    CONSTRAINT PK_GoodsReceiptItem PRIMARY KEY (GoodsReceiptItemId),
    CONSTRAINT FK_GoodsReceiptItem_GoodsReceipt FOREIGN KEY (GoodsReceiptId)
        REFERENCES dbo.GoodsReceipt(GoodsReceiptId),
    CONSTRAINT FK_GoodsReceiptItem_Ingredient FOREIGN KEY (IngredientId)
        REFERENCES dbo.Ingredient(IngredientId),
    CONSTRAINT FK_GoodsReceiptItem_Unit FOREIGN KEY (InputUnitId)
        REFERENCES dbo.Unit(UnitId)
);
CREATE NONCLUSTERED INDEX IX_GoodsReceiptItem_RestaurantIsolation
    ON dbo.GoodsReceiptItem(RestaurantId);
GO

CREATE TABLE dbo.Stocktake
(
    StocktakeId   uniqueidentifier NOT NULL,
    StocktakeCode varchar(50)      NOT NULL,
    Status        varchar(50)      NOT NULL,
    CreatedByRef  uniqueidentifier NOT NULL,
    ApprovedByRef uniqueidentifier NULL,
    CreatedAt     datetime         NOT NULL,
    ConfirmedAt   datetime         NULL,
    RestaurantId  uniqueidentifier NULL,

    CONSTRAINT PK_Stocktake PRIMARY KEY (StocktakeId)
);
CREATE NONCLUSTERED INDEX IX_Stocktake_RestaurantIsolation
    ON dbo.Stocktake(RestaurantId);
GO

CREATE TABLE dbo.StocktakeItem
(
    StocktakeItemId   uniqueidentifier NOT NULL,
    StocktakeId       uniqueidentifier NOT NULL,
    IngredientId      uniqueidentifier NOT NULL,
    SystemQuantity    decimal(18, 6)   NOT NULL,
    ActualQuantity    decimal(18, 6)   NULL,
    SnapshotVersion   binary(8)        NOT NULL,
    DiscrepancyReason nvarchar(max)    NULL,
    RestaurantId      uniqueidentifier NULL,

    CONSTRAINT PK_StocktakeItem PRIMARY KEY (StocktakeItemId),
    CONSTRAINT FK_StocktakeItem_Stocktake FOREIGN KEY (StocktakeId)
        REFERENCES dbo.Stocktake(StocktakeId),
    CONSTRAINT FK_StocktakeItem_Ingredient FOREIGN KEY (IngredientId)
        REFERENCES dbo.Ingredient(IngredientId)
);
CREATE NONCLUSTERED INDEX IX_StocktakeItem_RestaurantIsolation
    ON dbo.StocktakeItem(RestaurantId);
GO

CREATE TABLE dbo.StockIssue
(
    StockIssueId uniqueidentifier NOT NULL,
    CreatedByRef uniqueidentifier NOT NULL,
    CreatedAt    datetime2(7)     NOT NULL,
    Reason       nvarchar(1000)   NOT NULL,
    RequestHash  varchar(64)      NOT NULL,
    RestaurantId uniqueidentifier NULL,

    CONSTRAINT PK_StockIssue PRIMARY KEY (StockIssueId)
);
CREATE NONCLUSTERED INDEX IX_StockIssue_RestaurantIsolation
    ON dbo.StockIssue(RestaurantId);
GO

CREATE TABLE dbo.StockMovement
(
    StockMovementId    uniqueidentifier NOT NULL,
    IngredientId       uniqueidentifier NOT NULL,
    GoodsReceiptItemId uniqueidentifier NULL,
    StocktakeItemId    uniqueidentifier NULL,
    StockIssueId       uniqueidentifier NULL,
    MovementType       varchar(50)      NOT NULL,
    QuantityChange     decimal(18, 6)   NOT NULL,
    CookingEventRef    uniqueidentifier NULL,
    KitchenTaskRef      uniqueidentifier NULL,
    CookingCostSnapshot decimal(24, 8)  NULL,
    OrderItemRef       uniqueidentifier NULL,
    PerformedByRef     uniqueidentifier NULL,
    Reason             nvarchar(max)    NULL,
    CreatedAt          datetime         NOT NULL,
    RestaurantId       uniqueidentifier NULL,

    CONSTRAINT PK_StockMovement PRIMARY KEY (StockMovementId),
    CONSTRAINT FK_StockMovement_Ingredient FOREIGN KEY (IngredientId)
        REFERENCES dbo.Ingredient(IngredientId),
    CONSTRAINT FK_StockMovement_GoodsReceiptItem FOREIGN KEY (GoodsReceiptItemId)
        REFERENCES dbo.GoodsReceiptItem(GoodsReceiptItemId),
    CONSTRAINT FK_StockMovement_StocktakeItem FOREIGN KEY (StocktakeItemId)
        REFERENCES dbo.StocktakeItem(StocktakeItemId),
    CONSTRAINT FK_StockMovement_StockIssue FOREIGN KEY (StockIssueId)
        REFERENCES dbo.StockIssue(StockIssueId)
);
CREATE NONCLUSTERED INDEX IX_StockMovement_KitchenTaskRef_StockMovementId
    ON dbo.StockMovement(KitchenTaskRef, StockMovementId);
CREATE NONCLUSTERED INDEX IX_StockMovement_GoodsReceiptItemId
    ON dbo.StockMovement(GoodsReceiptItemId);
CREATE NONCLUSTERED INDEX IX_StockMovement_StockIssueId
    ON dbo.StockMovement(StockIssueId);
CREATE NONCLUSTERED INDEX IX_StockMovement_RestaurantIsolation
    ON dbo.StockMovement(RestaurantId);
GO
