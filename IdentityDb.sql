-- WARNING: Running this script deletes IdentityDb and all its existing data.
USE master;
GO

IF DB_ID(N'IdentityDb') IS NOT NULL
BEGIN
    ALTER DATABASE IdentityDb
        SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

    DROP DATABASE IdentityDb;
END;
GO

CREATE DATABASE IdentityDb COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE IdentityDb;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.[Role]
(
    RoleId      varchar(50)   NOT NULL,
    RoleName    nvarchar(50)  NOT NULL,
    Description nvarchar(max) NULL,

    CONSTRAINT PK_Role PRIMARY KEY (RoleId)
);
GO

CREATE TABLE dbo.[User]
(
    UserId              uniqueidentifier NOT NULL,
    RoleId              varchar(50)      NOT NULL,
    RestaurantId        uniqueidentifier NULL,
    ProvisioningPending bit              NOT NULL CONSTRAINT DF_User_ProvisioningPending DEFAULT (0),
    UserName            nvarchar(100)    NOT NULL,
    Email               nvarchar(255)    NOT NULL,
    PhoneNumber         varchar(20)      NULL,
    FullName            nvarchar(255)    NOT NULL,
    AvatarUrl           nvarchar(max)    NULL,
    PasswordHash        varchar(max)     NOT NULL,
    IsActive            bit              NOT NULL,
    CreatedAt           datetime         NOT NULL,
    UpdatedAt           datetime         NULL,

    CONSTRAINT PK_User PRIMARY KEY (UserId),
    CONSTRAINT FK_User_Role FOREIGN KEY (RoleId)
        REFERENCES dbo.[Role](RoleId)
);
CREATE NONCLUSTERED INDEX IX_User_RestaurantId
    ON dbo.[User](RestaurantId);
CREATE UNIQUE INDEX UX_User_UserName ON dbo.[User](UserName);
CREATE UNIQUE INDEX UX_User_Email ON dbo.[User](Email);
GO

CREATE TABLE dbo.UserSession
(
    UserSessionId    uniqueidentifier NOT NULL,
    UserId           uniqueidentifier NOT NULL,
    IpAddress        varchar(45)      NULL,
    UserAgent        nvarchar(max)    NULL,
    DeviceType       nvarchar(50)     NULL,
    RefreshTokenHash varchar(64)      NOT NULL,
    LoggedInAt       datetime         NOT NULL,
    ExpiresAt        datetime         NOT NULL,
    RevokedAt        datetime         NULL,

    CONSTRAINT PK_UserSession PRIMARY KEY (UserSessionId),
    CONSTRAINT FK_UserSession_User FOREIGN KEY (UserId)
        REFERENCES dbo.[User](UserId),
    CONSTRAINT UQ_UserSession_RefreshTokenHash
        UNIQUE (RefreshTokenHash)
);
GO

CREATE TABLE dbo.AuditLog
(
    AuditLogId uniqueidentifier NOT NULL,
    UserId     uniqueidentifier NULL,
    Action     varchar(100)     NOT NULL,
    EntityName varchar(100)     NOT NULL,
    EntityId   varchar(255)     NULL,
    OldValue   nvarchar(max)    NULL,
    NewValue   nvarchar(max)    NULL,
    IpAddress  varchar(45)      NULL,
    CreatedAt  datetime         NOT NULL,

    CONSTRAINT PK_AuditLog PRIMARY KEY (AuditLogId),
    CONSTRAINT FK_AuditLog_User FOREIGN KEY (UserId)
        REFERENCES dbo.[User](UserId)
);
GO

CREATE TABLE dbo.Notification
(
    NotificationId uniqueidentifier NOT NULL,
    RestaurantId   uniqueidentifier NOT NULL,
    EventKey       nvarchar(200)    NOT NULL,
    Type           nvarchar(80)     NOT NULL,
    Title          nvarchar(200)    NOT NULL,
    Message        nvarchar(2000)   NOT NULL,
    EntityType     nvarchar(40)     NOT NULL,
    EntityId       uniqueidentifier NOT NULL,
    CreatedAt      datetime2        NOT NULL,
    Suppressed     bit              NOT NULL CONSTRAINT DF_Notification_Suppressed DEFAULT (0),

    CONSTRAINT PK_Notification PRIMARY KEY (NotificationId)
);
CREATE UNIQUE NONCLUSTERED INDEX IX_Notification_EventKey
    ON dbo.Notification(EventKey);
CREATE NONCLUSTERED INDEX IX_Notification_RestaurantId_CreatedAt
    ON dbo.Notification(RestaurantId, CreatedAt);
GO

CREATE TABLE dbo.NotificationRecipient
(
    NotificationId uniqueidentifier NOT NULL,
    UserId         uniqueidentifier NOT NULL,
    IsCustomer     bit              NOT NULL,
    ReadAt         datetime2        NULL,

    CONSTRAINT PK_NotificationRecipient PRIMARY KEY (NotificationId, UserId),
    CONSTRAINT FK_NotificationRecipient_Notification FOREIGN KEY (NotificationId)
        REFERENCES dbo.Notification(NotificationId) ON DELETE CASCADE
);
CREATE NONCLUSTERED INDEX IX_NotificationRecipient_UserId_ReadAt
    ON dbo.NotificationRecipient(UserId, ReadAt);
GO

CREATE TABLE dbo.Announcement
(
    AnnouncementId uniqueidentifier NOT NULL,
    RestaurantId   uniqueidentifier NOT NULL,
    CreatedBy      uniqueidentifier NOT NULL,
    Title          nvarchar(200)    NOT NULL,
    Message        nvarchar(2000)   NOT NULL,
    AllStaff       bit              NOT NULL,
    RecipientRoles nvarchar(200)    NOT NULL,
    Version        uniqueidentifier NOT NULL,
    CreatedAt      datetime2        NOT NULL,
    SentAt         datetime2        NULL,
    NotificationId uniqueidentifier NULL,

    CONSTRAINT PK_Announcement PRIMARY KEY (AnnouncementId)
);
CREATE NONCLUSTERED INDEX IX_Announcement_RestaurantId_CreatedAt
    ON dbo.Announcement(RestaurantId, CreatedAt);
GO

CREATE TABLE dbo.NotificationSetting
(
    RestaurantId uniqueidentifier NOT NULL,
    Type         nvarchar(80)     NOT NULL,
    Enabled      bit              NOT NULL,

    CONSTRAINT PK_NotificationSetting PRIMARY KEY (RestaurantId, Type)
);
GO

CREATE TABLE dbo.StaffTransfer
(
    StaffTransferId    uniqueidentifier NOT NULL,
    UserId             uniqueidentifier NOT NULL,
    SourceRestaurantId uniqueidentifier NOT NULL,
    TargetRestaurantId uniqueidentifier NOT NULL,
    RequestedBy        uniqueidentifier NOT NULL,
    WasActive          bit              NOT NULL,
    CompletedAt        datetime2        NULL,
    Status             nvarchar(20)     NOT NULL,
    Message            nvarchar(500)    NULL,
    CreatedAt          datetime2        NOT NULL,

    CONSTRAINT PK_StaffTransfer PRIMARY KEY (StaffTransferId)
);
CREATE NONCLUSTERED INDEX IX_StaffTransfer_UserId_Status
    ON dbo.StaffTransfer(UserId, Status);
GO
