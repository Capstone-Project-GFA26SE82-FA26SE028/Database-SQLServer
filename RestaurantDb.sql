-- WARNING: Running this script deletes RestaurantDb and all its existing data.
USE master;
GO

IF DB_ID(N'RestaurantDb') IS NOT NULL
BEGIN
    ALTER DATABASE RestaurantDb
        SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

    DROP DATABASE RestaurantDb;
END;
GO

CREATE DATABASE RestaurantDb COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE RestaurantDb;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.Restaurant
(
    RestaurantId   uniqueidentifier NOT NULL,
    RestaurantName nvarchar(255)    NOT NULL,
    TaxCode        varchar(50)      NULL,
    Address        nvarchar(500)    NOT NULL,
    Hotline        varchar(20)      NULL,
    LogoUrl        nvarchar(max)    NULL,
    TimeZone       varchar(100)     NOT NULL,
    Latitude       decimal(9, 6)    NULL,
    Longitude      decimal(9, 6)    NULL,
    CreatedAt      datetime2        NOT NULL CONSTRAINT DF_Restaurant_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Restaurant PRIMARY KEY (RestaurantId)
);
GO

CREATE TABLE dbo.RestaurantStaff
(
    RestaurantId uniqueidentifier NOT NULL,
    UserIdRef    uniqueidentifier NOT NULL,
    IsActive     bit              NOT NULL,

    CONSTRAINT PK_RestaurantStaff PRIMARY KEY (RestaurantId, UserIdRef),
    CONSTRAINT FK_RestaurantStaff_Restaurant FOREIGN KEY (RestaurantId)
        REFERENCES dbo.Restaurant(RestaurantId)
);
GO

CREATE TABLE dbo.OpeningHour
(
    OpeningHourId uniqueidentifier NOT NULL,
    RestaurantId  uniqueidentifier NOT NULL,
    DayOfWeek     int              NOT NULL,
    OpenAt        time(0)          NOT NULL,
    CloseAt       time(0)          NOT NULL,

    CONSTRAINT PK_OpeningHour PRIMARY KEY (OpeningHourId),
    CONSTRAINT FK_OpeningHour_Restaurant FOREIGN KEY (RestaurantId)
        REFERENCES dbo.Restaurant(RestaurantId)
);
GO

CREATE TABLE dbo.Area
(
    AreaId       uniqueidentifier NOT NULL,
    RestaurantId uniqueidentifier NOT NULL,
    AreaCode     nvarchar(50)     NOT NULL,
    AreaName     nvarchar(100)    NOT NULL,
    ServiceType  varchar(50)      NOT NULL,
    SpaceType    varchar(50)      NOT NULL,
    IsActive     bit              NOT NULL,
    CreatedAt    datetime2        NOT NULL CONSTRAINT DF_Area_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Area PRIMARY KEY (AreaId),
    CONSTRAINT FK_Area_Restaurant FOREIGN KEY (RestaurantId)
        REFERENCES dbo.Restaurant(RestaurantId)
);
GO

CREATE TABLE dbo.[Table]
(
    TableId        uniqueidentifier NOT NULL,
    AreaId         uniqueidentifier NOT NULL,
    TableCode      nvarchar(50)     NOT NULL,
    Capacity       int              NOT NULL,
    PositionX      decimal(10, 2)   NULL,
    PositionY      decimal(10, 2)   NULL,
    IsActive       bit              NOT NULL,
    CleaningStatus varchar(50)      NOT NULL,
    Version        rowversion       NOT NULL,
    CreatedAt      datetime2        NOT NULL CONSTRAINT DF_Table_CreatedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Table PRIMARY KEY (TableId),
    CONSTRAINT FK_Table_Area FOREIGN KEY (AreaId)
        REFERENCES dbo.Area(AreaId)
);
GO

CREATE TABLE dbo.Qr
(
    QrId      uniqueidentifier NOT NULL,
    TableId   uniqueidentifier NOT NULL,
    TokenHash varchar(255)     NOT NULL,
    ImageUrl  nvarchar(2048)   NULL,
    CreatedAt datetime         NOT NULL,
    RevokedAt datetime         NULL,

    CONSTRAINT PK_Qr PRIMARY KEY (QrId),
    CONSTRAINT FK_Qr_Table FOREIGN KEY (TableId)
        REFERENCES dbo.[Table](TableId)
);
GO

CREATE TABLE dbo.Reservation
(
    ReservationId   uniqueidentifier NOT NULL,
    RestaurantId    uniqueidentifier NOT NULL,
    RequestedAreaId uniqueidentifier NULL,
    ContactName     nvarchar(255)    NOT NULL,
    Phone           varchar(20)      NOT NULL,
    PartySize       int              NOT NULL,
    StartAt         datetime         NOT NULL,
    EndAt           datetime         NOT NULL,
    HoldUntil       datetime         NULL,
    Status          varchar(50)      NOT NULL,
    ApprovedByRef   uniqueidentifier NULL,
    ConfirmedAt     datetime         NULL,
    CancelledAt     datetime         NULL,
    CancelledByRef  uniqueidentifier NULL,
    CustomerUserRef uniqueidentifier NULL,

    CONSTRAINT PK_Reservation PRIMARY KEY (ReservationId),
    CONSTRAINT FK_Reservation_Restaurant FOREIGN KEY (RestaurantId)
        REFERENCES dbo.Restaurant(RestaurantId),
    CONSTRAINT FK_Reservation_RequestedArea FOREIGN KEY (RequestedAreaId)
        REFERENCES dbo.Area(AreaId)
);
CREATE NONCLUSTERED INDEX IX_Reservation_RestaurantId_Status_StartAt
    ON dbo.Reservation(RestaurantId, Status, StartAt);
CREATE NONCLUSTERED INDEX IX_Reservation_RequestedAreaId
    ON dbo.Reservation(RequestedAreaId);
CREATE NONCLUSTERED INDEX IX_Reservation_CustomerUserRef_StartAt
    ON dbo.Reservation(CustomerUserRef, StartAt);
GO

CREATE TABLE dbo.ReservationTable
(
    ReservationId uniqueidentifier NOT NULL,
    TableId       uniqueidentifier NOT NULL,

    CONSTRAINT PK_ReservationTable PRIMARY KEY (ReservationId, TableId),
    CONSTRAINT FK_ReservationTable_Reservation FOREIGN KEY (ReservationId)
        REFERENCES dbo.Reservation(ReservationId),
    CONSTRAINT FK_ReservationTable_Table FOREIGN KEY (TableId)
        REFERENCES dbo.[Table](TableId)
);
GO

CREATE TABLE dbo.TableSession
(
    TableSessionId     uniqueidentifier NOT NULL,
    ReservationId      uniqueidentifier NULL,
    PartySize          int              NOT NULL,
    Status             varchar(50)      NOT NULL,
    OpenedAt           datetime         NOT NULL,
    ClosedAt           datetime         NULL,
    OpenedByRef        uniqueidentifier NULL,
    JoinCodeHash       varchar(255)     NULL,
    JoinCodeSetAt      datetime         NULL,
    LoyaltyCustomerRef uniqueidentifier NULL,
    PrebillPrintedAt   datetime         NULL,

    CONSTRAINT PK_TableSession PRIMARY KEY (TableSessionId),
    CONSTRAINT FK_TableSession_Reservation FOREIGN KEY (ReservationId)
        REFERENCES dbo.Reservation(ReservationId)
);
-- Mỗi reservation tối đa một session. ReservationId NULL dành cho khách không đặt trước.
CREATE UNIQUE NONCLUSTERED INDEX UX_TableSession_ReservationId
    ON dbo.TableSession(ReservationId)
    WHERE ReservationId IS NOT NULL;
GO

CREATE TABLE dbo.SessionTable
(
    SessionTableId uniqueidentifier NOT NULL,
    TableSessionId uniqueidentifier NOT NULL,
    TableId        uniqueidentifier NOT NULL,
    AssignedAt     datetime         NOT NULL,
    ReleasedAt     datetime         NULL,
    ChangedByRef   uniqueidentifier NULL,
    MoveReason     nvarchar(500)    NULL,

    CONSTRAINT PK_SessionTable PRIMARY KEY (SessionTableId),
    CONSTRAINT FK_SessionTable_TableSession FOREIGN KEY (TableSessionId)
        REFERENCES dbo.TableSession(TableSessionId),
    CONSTRAINT FK_SessionTable_Table FOREIGN KEY (TableId)
        REFERENCES dbo.[Table](TableId)
);
GO

CREATE TABLE dbo.ServiceRequest
(
    ServiceRequestId uniqueidentifier NOT NULL,
    TableSessionId   uniqueidentifier NOT NULL,
    Type             varchar(50)      NOT NULL,
    Status           varchar(50)      NOT NULL,
    RequestedAt      datetime         NOT NULL,
    AcknowledgedAt   datetime         NULL,
    CompletedAt      datetime         NULL,
    HandledByRef     uniqueidentifier NULL,

    CONSTRAINT PK_ServiceRequest PRIMARY KEY (ServiceRequestId),
    CONSTRAINT FK_ServiceRequest_TableSession FOREIGN KEY (TableSessionId)
        REFERENCES dbo.TableSession(TableSessionId)
);
GO

CREATE TABLE dbo.GuestAccess
(
    GuestAccessId  uniqueidentifier NOT NULL,
    TableSessionId uniqueidentifier NOT NULL,
    TokenHash      varchar(255)     NOT NULL,
    CreatedAt      datetime         NOT NULL,
    ExpiredAt      datetime         NOT NULL,
    RevokedAt      datetime         NULL,

    CONSTRAINT PK_GuestAccess PRIMARY KEY (GuestAccessId),
    CONSTRAINT FK_GuestAccess_TableSession FOREIGN KEY (TableSessionId)
        REFERENCES dbo.TableSession(TableSessionId)
);
GO

CREATE TABLE dbo.NotificationOutbox
(
    NotificationOutboxId uniqueidentifier NOT NULL,
    RestaurantId         uniqueidentifier NOT NULL,
    EventKey             nvarchar(200)    NOT NULL,
    Payload              nvarchar(max)    NOT NULL,
    CreatedAt            datetime2        NOT NULL,
    NextAttemptAt        datetime2        NOT NULL,
    ProcessedAt          datetime2        NULL,
    Attempts             int              NOT NULL,
    LastError            nvarchar(100)    NULL,

    CONSTRAINT PK_NotificationOutbox PRIMARY KEY (NotificationOutboxId)
);
CREATE UNIQUE NONCLUSTERED INDEX IX_NotificationOutbox_EventKey
    ON dbo.NotificationOutbox(EventKey);
CREATE NONCLUSTERED INDEX IX_NotificationOutbox_ProcessedAt_NextAttemptAt
    ON dbo.NotificationOutbox(ProcessedAt, NextAttemptAt);
GO

CREATE TABLE dbo.StaffTransferReceipt
(
    StaffTransferReceiptId uniqueidentifier NOT NULL,
    UserId                 uniqueidentifier NOT NULL,
    SourceRestaurantId     uniqueidentifier NOT NULL,
    TargetRestaurantId     uniqueidentifier NOT NULL,
    Status                 nvarchar(20)     NOT NULL,
    Message                nvarchar(500)    NULL,
    CreatedAt              datetime2        NOT NULL,

    CONSTRAINT PK_StaffTransferReceipt PRIMARY KEY (StaffTransferReceiptId)
);
GO

CREATE TABLE dbo.TableTransferSession
(
    OperationId     uniqueidentifier NOT NULL,
    SourceSessionId uniqueidentifier NOT NULL,
    TargetSessionId uniqueidentifier NOT NULL,
    TargetTableId   uniqueidentifier NOT NULL,
    ActorId         uniqueidentifier NOT NULL,
    RestaurantId    uniqueidentifier NOT NULL,
    RequestHash     nvarchar(64)     NOT NULL,
    Mode            nvarchar(10)     NOT NULL,
    Reason          nvarchar(1000)   NOT NULL,
    Status          nvarchar(20)     NOT NULL,
    CreatedAt       datetime2        NOT NULL,
    TargetCreated   bit              NOT NULL,

    CONSTRAINT PK_TableTransferSession PRIMARY KEY (OperationId)
);
CREATE NONCLUSTERED INDEX IX_TableTransferSession_Source
    ON dbo.TableTransferSession(SourceSessionId, Status);
CREATE NONCLUSTERED INDEX IX_TableTransferSession_Target
    ON dbo.TableTransferSession(TargetSessionId, Status);
GO

CREATE TABLE dbo.RestaurantRegistration
(
    RegistrationId               uniqueidentifier NOT NULL,
    ApplicantUserRef             uniqueidentifier NOT NULL,
    NewAccount                   bit              NOT NULL,
    Email                        nvarchar(255)    NOT NULL,
    RestaurantDetails            nvarchar(max)    NOT NULL,
    BusinessCertificateAssetId   varchar(100)     NOT NULL,
    FoodSafetyCertificateAssetId varchar(100)     NOT NULL,
    Status                       varchar(20)      NOT NULL,
    SubmittedAt                  datetime2(7)     NOT NULL,
    ReviewedAt                   datetime2(7)     NULL,
    ReviewedByRef                uniqueidentifier NULL,
    RestaurantId                 uniqueidentifier NULL,

    CONSTRAINT PK_RestaurantRegistration PRIMARY KEY (RegistrationId),
    CONSTRAINT FK_RestaurantRegistration_Restaurant FOREIGN KEY (RestaurantId)
        REFERENCES dbo.Restaurant(RestaurantId),
    CONSTRAINT CK_RestaurantRegistration_Status CHECK (
        ([Status] = 'Pending' AND [RestaurantId] IS NULL AND [ReviewedByRef] IS NULL AND [ReviewedAt] IS NULL)
        OR ([Status] IN ('Provisioning', 'Approved') AND [RestaurantId] IS NOT NULL AND [ReviewedByRef] IS NOT NULL AND [ReviewedAt] IS NOT NULL)
    ),
    CONSTRAINT CK_RestaurantRegistration_Details CHECK (ISJSON([RestaurantDetails]) = 1)
);
CREATE UNIQUE NONCLUSTERED INDEX UX_RestaurantRegistration_Applicant
    ON dbo.RestaurantRegistration(ApplicantUserRef);
CREATE UNIQUE NONCLUSTERED INDEX UX_RestaurantRegistration_Restaurant
    ON dbo.RestaurantRegistration(RestaurantId)
    WHERE RestaurantId IS NOT NULL;
CREATE NONCLUSTERED INDEX IX_RestaurantRegistration_Review
    ON dbo.RestaurantRegistration(Status, SubmittedAt DESC, RegistrationId);
GO
