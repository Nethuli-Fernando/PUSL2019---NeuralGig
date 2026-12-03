SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE master;
GO

-- Creating database
IF DB_ID('FreelanceDB') IS NOT NULL
BEGIN
    ALTER DATABASE FreelanceDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FreelanceDB;
END
GO

CREATE DATABASE FreelanceDB;
GO
USE FreelanceDB;
GO

-- AI_Category
CREATE TABLE AI_Category (
    CategoryID    INT IDENTITY PRIMARY KEY,
    CategoryName  NVARCHAR(100) NOT NULL UNIQUE,
    Description   NVARCHAR(255) NOT NULL
);

-- AI_Skill
CREATE TABLE AI_Skill (
    SkillID      INT IDENTITY PRIMARY KEY,
    SkillName    NVARCHAR(100) NOT NULL UNIQUE,
    CategoryID   INT NOT NULL REFERENCES AI_Category(CategoryID),
    Description  NVARCHAR(255) NULL
);

-- Freelancer
CREATE TABLE Freelancer (
    FreelancerID     INT IDENTITY PRIMARY KEY,
    FirstName        NVARCHAR(50)  NOT NULL,
    LastName         NVARCHAR(50)  NOT NULL,
    Email            NVARCHAR(100) NOT NULL UNIQUE CHECK (Email LIKE '%_@_%._%'),
    Headline         NVARCHAR(150) NULL,
    Country          NVARCHAR(50)  NOT NULL,
    HourlyRate       DECIMAL(10,2) NOT NULL CHECK (HourlyRate > 0),
    ExperienceYears  INT NOT NULL DEFAULT 0 CHECK (ExperienceYears >= 0),
    Availability     NVARCHAR(20)  NOT NULL DEFAULT 'Available'
                     CHECK (Availability IN ('Available', 'Busy', 'Unavailable')),
    JoinedDate       DATE NOT NULL DEFAULT GETDATE(),
    AvgRating        DECIMAL(3,2) NULL CHECK (AvgRating BETWEEN 1 AND 5)
);

-- Client
CREATE TABLE Client (
    ClientID      INT IDENTITY PRIMARY KEY,
    ClientName    NVARCHAR(100) NOT NULL,
    Email         NVARCHAR(100) NOT NULL UNIQUE CHECK (Email LIKE '%_@_%._%'),
    Organization  NVARCHAR(100) NOT NULL,
    ContactNo     NVARCHAR(20)  NOT NULL,
    City          NVARCHAR(50)  NOT NULL,
    Country       NVARCHAR(50)  NOT NULL,
    CreatedDate   DATE NOT NULL DEFAULT GETDATE()
);

-- AdminStaff
CREATE TABLE AdminStaff (
    AdminID      INT IDENTITY PRIMARY KEY,
    FullName     NVARCHAR(100) NOT NULL,
    Email        NVARCHAR(100) NOT NULL UNIQUE CHECK (Email LIKE '%_@_%._%'),
    Role         NVARCHAR(20)  NOT NULL DEFAULT 'Administrator'
                 CHECK (Role IN ('Administrator', 'Manager', 'Support')),
    CreatedDate  DATE NOT NULL DEFAULT GETDATE()
);

-- AI_Service
CREATE TABLE AI_Service (
    ServiceID             INT IDENTITY PRIMARY KEY,
    CategoryID            INT NOT NULL REFERENCES AI_Category(CategoryID),
    ServiceName           NVARCHAR(100) NOT NULL UNIQUE,
    Description           NVARCHAR(500) NOT NULL,
    BasePrice             DECIMAL(10,2) NOT NULL CHECK (BasePrice > 0),
    StandardDeliveryDays  INT NOT NULL CHECK (StandardDeliveryDays > 0)
);

-- Freelancer_Skill
CREATE TABLE Freelancer_Skill (
    FreelancerID      INT NOT NULL REFERENCES Freelancer(FreelancerID) ON DELETE CASCADE,
    SkillID           INT NOT NULL REFERENCES AI_Skill(SkillID),
    ProficiencyLevel  NVARCHAR(20) NOT NULL DEFAULT 'Intermediate'
                      CHECK (ProficiencyLevel IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    YearsOfExperience DECIMAL(3,1) NOT NULL DEFAULT 1 CHECK (YearsOfExperience >= 0),
    IsVerified        BIT NOT NULL DEFAULT 0,
    PRIMARY KEY (FreelancerID, SkillID)
);

-- Freelancer_Service
CREATE TABLE Freelancer_Service (
    FreelancerID  INT NOT NULL REFERENCES Freelancer(FreelancerID) ON DELETE CASCADE,
    ServiceID     INT NOT NULL REFERENCES AI_Service(ServiceID),
    CustomRate    DECIMAL(10,2) NOT NULL CHECK (CustomRate > 0),
    DeliveryDays  INT NOT NULL CHECK (DeliveryDays > 0),
    IsAvailable   BIT NOT NULL DEFAULT 1,
    PRIMARY KEY (FreelancerID, ServiceID)
);

-- Project
CREATE TABLE Project (
    ProjectID    INT IDENTITY PRIMARY KEY,
    ClientID     INT NOT NULL REFERENCES Client(ClientID),
    CategoryID   INT NOT NULL REFERENCES AI_Category(CategoryID),
    Title        NVARCHAR(150) NOT NULL,
    Description  NVARCHAR(MAX) NOT NULL,
    Budget       DECIMAL(10,2) NOT NULL CHECK (Budget > 0),
    PostedDate   DATE NOT NULL DEFAULT GETDATE(),
    Deadline     DATE NOT NULL,
    Status       NVARCHAR(30) NOT NULL DEFAULT 'Open'
                 CHECK (Status IN ('Open', 'In Progress', 'Completed', 'Cancelled')),
    CHECK (Deadline >= PostedDate)
);

-- Project_Requirement
CREATE TABLE Project_Requirement (
    RequirementID   INT IDENTITY PRIMARY KEY,
    ProjectID       INT NOT NULL REFERENCES Project(ProjectID) ON DELETE CASCADE,
    SkillID         INT NOT NULL REFERENCES AI_Skill(SkillID),
    Description     NVARCHAR(300) NULL,
    MinProficiency  NVARCHAR(20) NOT NULL DEFAULT 'Beginner'
                    CHECK (MinProficiency IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    MinExperience   DECIMAL(3,1) NOT NULL DEFAULT 0 CHECK (MinExperience >= 0),
    IsMandatory     BIT NOT NULL DEFAULT 1,
    UNIQUE (ProjectID, SkillID)
);

-- Proposal
CREATE TABLE Proposal (
    ProposalID     INT IDENTITY PRIMARY KEY,
    ProjectID      INT NOT NULL REFERENCES Project(ProjectID),
    FreelancerID   INT NOT NULL REFERENCES Freelancer(FreelancerID),
    BidAmount      DECIMAL(10,2) NOT NULL CHECK (BidAmount > 0),
    DeliveryDays   INT NOT NULL CHECK (DeliveryDays > 0),
    Message        NVARCHAR(300) NULL,
    Status         NVARCHAR(20) NOT NULL DEFAULT 'Submitted'
                   CHECK (Status IN ('Submitted', 'Accepted', 'Rejected', 'Withdrawn')),
    SubmittedDate  DATE NOT NULL DEFAULT GETDATE(),
    UNIQUE (ProjectID, FreelancerID),
    UNIQUE (ProposalID, ProjectID, FreelancerID)
);

-- Assignment
CREATE TABLE Assignment (
    AssignmentID       INT IDENTITY PRIMARY KEY,
    ProjectID          INT NOT NULL UNIQUE REFERENCES Project(ProjectID),
    FreelancerID       INT NOT NULL REFERENCES Freelancer(FreelancerID),
    ProposalID         INT NOT NULL UNIQUE,
    AgreedAmount       DECIMAL(10,2) NOT NULL CHECK (AgreedAmount > 0),
    AmountPaid         DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (AmountPaid >= 0),
    OutstandingAmount  AS (AgreedAmount - AmountPaid) PERSISTED,
    StartDate          DATE NOT NULL DEFAULT GETDATE(),
    EndDate            DATE NULL,
    Status             NVARCHAR(20) NOT NULL DEFAULT 'Active'
                       CHECK (Status IN ('Active', 'Completed', 'Cancelled')),
    FOREIGN KEY (ProposalID, ProjectID, FreelancerID)
        REFERENCES Proposal(ProposalID, ProjectID, FreelancerID),
    CHECK (EndDate IS NULL OR EndDate >= StartDate),
    CHECK (AmountPaid <= AgreedAmount)
);

-- Payment
CREATE TABLE Payment (
    PaymentID      INT IDENTITY PRIMARY KEY,
    AssignmentID   INT NOT NULL REFERENCES Assignment(AssignmentID),
    Amount         DECIMAL(10,2) NOT NULL CHECK (Amount > 0),
    PaymentType    NVARCHAR(20) NOT NULL DEFAULT 'Milestone'
                   CHECK (PaymentType IN ('Advance', 'Milestone', 'Final')),
    PaymentMethod  NVARCHAR(30) NOT NULL
                   CHECK (PaymentMethod IN ('Bank Transfer', 'Card', 'PayPal')),
    Status         NVARCHAR(20) NOT NULL DEFAULT 'Pending'
                   CHECK (Status IN ('Pending', 'Paid', 'Failed')),
    PaymentDate    DATE NULL,
    CHECK (Status <> 'Paid' OR PaymentDate IS NOT NULL)
);

-- Review
CREATE TABLE Review (
    ReviewID      INT IDENTITY PRIMARY KEY,
    AssignmentID  INT NOT NULL REFERENCES Assignment(AssignmentID),
    ReviewerRole  NVARCHAR(10) NOT NULL CHECK (ReviewerRole IN ('Client', 'Freelancer')),
    Rating        INT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
    Comments      NVARCHAR(500) NULL,
    ReviewDate    DATE NOT NULL DEFAULT GETDATE(),
    UNIQUE (AssignmentID, ReviewerRole)
);

-- Complaint
CREATE TABLE Complaint (
    ComplaintID       INT IDENTITY PRIMARY KEY,
    ProjectID         INT NOT NULL REFERENCES Project(ProjectID),
    ClientID          INT NULL REFERENCES Client(ClientID),
    FreelancerID      INT NULL REFERENCES Freelancer(FreelancerID),
    Subject           NVARCHAR(150) NOT NULL,
    Details           NVARCHAR(500) NOT NULL,
    Status            NVARCHAR(20) NOT NULL DEFAULT 'Open'
                      CHECK (Status IN ('Open', 'Under Review', 'Resolved', 'Dismissed')),
    HandledByAdminID  INT NULL REFERENCES AdminStaff(AdminID),
    CreatedDate       DATE NOT NULL DEFAULT GETDATE(),
    ResolvedDate      DATE NULL,
    CHECK ((ClientID IS NOT NULL AND FreelancerID IS NULL)
        OR (ClientID IS NULL AND FreelancerID IS NOT NULL)),
    CHECK (ResolvedDate IS NULL OR ResolvedDate >= CreatedDate),
    CHECK (Status NOT IN ('Resolved', 'Dismissed')
        OR (ResolvedDate IS NOT NULL AND HandledByAdminID IS NOT NULL))
);

-- Portfolio
CREATE TABLE Portfolio (
    PortfolioID    INT IDENTITY PRIMARY KEY,
    FreelancerID   INT NOT NULL REFERENCES Freelancer(FreelancerID) ON DELETE CASCADE,
    CategoryID     INT NOT NULL REFERENCES AI_Category(CategoryID),
    Title          NVARCHAR(150) NOT NULL,
    Description    NVARCHAR(500) NOT NULL,
    ToolsUsed      NVARCHAR(200) NULL,
    ProjectURL     NVARCHAR(255) NULL CHECK (ProjectURL LIKE 'https://%'),
    PublishedDate  DATE NOT NULL DEFAULT GETDATE(),
    Status         NVARCHAR(20) NOT NULL DEFAULT 'Published'
                   CHECK (Status IN ('Draft', 'Published'))
);

-- UserAccount
CREATE TABLE UserAccount (
    AccountID      INT IDENTITY PRIMARY KEY,
    Email          NVARCHAR(100) NOT NULL UNIQUE CHECK (Email LIKE '%_@_%._%'),
    AccountRole    NVARCHAR(20) NOT NULL CHECK (AccountRole IN ('Freelancer', 'Client', 'Admin')),
    AuthProvider   NVARCHAR(20) NOT NULL DEFAULT 'Email' CHECK (AuthProvider IN ('Google', 'Email')),
    PasswordHash   VARBINARY(32) NULL,
    FreelancerID   INT NULL REFERENCES Freelancer(FreelancerID) ON DELETE CASCADE,
    ClientID       INT NULL REFERENCES Client(ClientID) ON DELETE CASCADE,
    AdminID        INT NULL REFERENCES AdminStaff(AdminID) ON DELETE CASCADE,
    IsActive       BIT NOT NULL DEFAULT 1,
    CreatedDate    DATE NOT NULL DEFAULT GETDATE(),
    LastLoginDate  DATETIME2(0) NULL,
    CHECK ((AccountRole = 'Freelancer' AND FreelancerID IS NOT NULL AND ClientID IS NULL AND AdminID IS NULL)
        OR (AccountRole = 'Client'     AND ClientID IS NOT NULL AND FreelancerID IS NULL AND AdminID IS NULL)
        OR (AccountRole = 'Admin'      AND AdminID IS NOT NULL AND FreelancerID IS NULL AND ClientID IS NULL)),
    CHECK (AuthProvider = 'Google' OR PasswordHash IS NOT NULL)
);
GO
-- Indexes
CREATE UNIQUE INDEX UX_UA_Freelancer ON UserAccount(FreelancerID) WHERE FreelancerID IS NOT NULL;
CREATE UNIQUE INDEX UX_UA_Client     ON UserAccount(ClientID)     WHERE ClientID IS NOT NULL;
CREATE UNIQUE INDEX UX_UA_Admin      ON UserAccount(AdminID)      WHERE AdminID IS NOT NULL;
CREATE INDEX IX_Project_Client        ON Project(ClientID);
CREATE INDEX IX_Project_Status        ON Project(Status);
CREATE INDEX IX_Proposal_Freelancer   ON Proposal(FreelancerID);
CREATE INDEX IX_Assignment_Freelancer ON Assignment(FreelancerID);
CREATE INDEX IX_Payment_Assignment    ON Payment(AssignmentID);
CREATE INDEX IX_Portfolio_Freelancer  ON Portfolio(FreelancerID);
GO
