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

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE FreelanceDB;
GO

-- Functions
CREATE OR ALTER FUNCTION dbo.fn_ProficiencyRank (@Level NVARCHAR(20))
RETURNS INT
AS
BEGIN
    RETURN CASE @Level
        WHEN 'Beginner'     THEN 1
        WHEN 'Intermediate' THEN 2
        WHEN 'Advanced'     THEN 3
        WHEN 'Expert'       THEN 4
        ELSE 0
    END;
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_FreelancerSkillMatch (@FreelancerID INT, @ProjectID INT)
RETURNS DECIMAL(5,2)
AS
BEGIN
    DECLARE @Total INT, @Met INT;

    SELECT @Total = COUNT(*) FROM Project_Requirement WHERE ProjectID = @ProjectID;
    IF @Total = 0 RETURN 100;

    SELECT @Met = COUNT(*)
    FROM Project_Requirement pr
    JOIN Freelancer_Skill fs ON fs.SkillID = pr.SkillID AND fs.FreelancerID = @FreelancerID
    WHERE pr.ProjectID = @ProjectID
      AND dbo.fn_ProficiencyRank(fs.ProficiencyLevel) >= dbo.fn_ProficiencyRank(pr.MinProficiency)
      AND fs.YearsOfExperience >= pr.MinExperience;

    RETURN @Met * 100.0 / @Total;
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_FreelancerAvgRating (@FreelancerID INT)
RETURNS DECIMAL(3,2)
AS
BEGIN
    RETURN (SELECT AVG(CAST(r.Rating AS DECIMAL(5,2)))
            FROM Review r
            JOIN Assignment a ON a.AssignmentID = r.AssignmentID
            WHERE a.FreelancerID = @FreelancerID AND r.ReviewerRole = 'Client');
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_PlatformFee (@Amount DECIMAL(10,2))
RETURNS DECIMAL(10,2)
AS
BEGIN
    IF @Amount IS NULL OR @Amount <= 0 RETURN 0;
    IF @Amount * 0.10 < 5 RETURN 5;
    RETURN ROUND(@Amount * 0.10, 2);
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_ClientTotalSpend (@ClientID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    RETURN ISNULL((SELECT SUM(pay.Amount)
                   FROM Payment pay
                   JOIN Assignment a ON a.AssignmentID = pay.AssignmentID
                   JOIN Project p    ON p.ProjectID    = a.ProjectID
                   WHERE p.ClientID = @ClientID AND pay.Status = 'Paid'), 0);
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_ProjectDaysRemaining (@ProjectID INT)
RETURNS INT
AS
BEGIN
    RETURN (SELECT DATEDIFF(DAY, GETDATE(), Deadline) FROM Project WHERE ProjectID = @ProjectID);
END;
GO

-- Triggers
CREATE OR ALTER TRIGGER trg_Proposal_Validate
ON Proposal AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Project p ON p.ProjectID = i.ProjectID
               WHERE p.Status <> 'Open' OR i.SubmittedDate < p.PostedDate)
        THROW 50001, 'Proposals can only be sent to Open projects.', 1;
END;
GO
CREATE OR ALTER TRIGGER trg_Assignment_AfterInsert
ON Assignment AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE Project SET Status = 'In Progress'
    WHERE Status = 'Open' AND ProjectID IN (SELECT ProjectID FROM inserted);

    UPDATE Proposal SET Status = 'Accepted'
    WHERE ProposalID IN (SELECT ProposalID FROM inserted);

    UPDATE pr SET Status = 'Rejected'
    FROM Proposal pr JOIN inserted i ON i.ProjectID = pr.ProjectID
    WHERE pr.ProposalID <> i.ProposalID AND pr.Status = 'Submitted';

    UPDATE Freelancer SET Availability = 'Busy'
    WHERE FreelancerID IN (SELECT FreelancerID FROM inserted WHERE Status = 'Active');
END;
GO
CREATE OR ALTER TRIGGER trg_Assignment_StatusSync
ON Assignment AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Status) RETURN;

    UPDATE p SET Status = i.Status
    FROM Project p
    JOIN inserted i ON i.ProjectID = p.ProjectID
    JOIN deleted  d ON d.AssignmentID = i.AssignmentID
    WHERE d.Status = 'Active' AND i.Status IN ('Completed', 'Cancelled');
    UPDATE a SET EndDate = IIF(GETDATE() < a.StartDate, a.StartDate, CAST(GETDATE() AS DATE))
    FROM Assignment a JOIN inserted i ON i.AssignmentID = a.AssignmentID
    WHERE i.Status IN ('Completed', 'Cancelled') AND a.EndDate IS NULL;

    UPDATE Freelancer SET Availability = 'Available'
    WHERE Availability = 'Busy'
      AND FreelancerID IN (SELECT FreelancerID FROM inserted WHERE Status IN ('Completed', 'Cancelled'))
      AND FreelancerID NOT IN (SELECT FreelancerID FROM Assignment WHERE Status = 'Active');
END;
GO
CREATE OR ALTER TRIGGER trg_Payment_UpdateAssignment
ON Payment AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE a
    SET AmountPaid = ISNULL((SELECT SUM(Amount) FROM Payment p
                             WHERE p.AssignmentID = a.AssignmentID AND p.Status = 'Paid'), 0)
    FROM Assignment a
    WHERE a.AssignmentID IN (SELECT AssignmentID FROM inserted
                             UNION SELECT AssignmentID FROM deleted);
END;
GO
CREATE OR ALTER TRIGGER trg_Review_UpdateFreelancerRating
ON Review AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN Assignment a ON a.AssignmentID = i.AssignmentID
               WHERE a.Status <> 'Completed' OR i.ReviewDate < a.EndDate)
        THROW 50002, 'Reviews are only allowed after the work is completed.', 1;

    UPDATE Freelancer
    SET AvgRating = dbo.fn_FreelancerAvgRating(FreelancerID)
    WHERE FreelancerID IN (SELECT a.FreelancerID FROM Assignment a
                           WHERE a.AssignmentID IN (SELECT AssignmentID FROM inserted
                                                    UNION SELECT AssignmentID FROM deleted));
END;
GO

-- Views
CREATE OR ALTER VIEW vw_FreelancerProjectSummary
AS
SELECT f.FreelancerID,
       f.FirstName + ' ' + f.LastName AS FreelancerName,
       f.Country, f.HourlyRate, f.Availability, f.AvgRating,
       (SELECT COUNT(*) FROM Proposal p   WHERE p.FreelancerID = f.FreelancerID)                           AS ProposalsSent,
       (SELECT COUNT(*) FROM Proposal p   WHERE p.FreelancerID = f.FreelancerID AND p.Status = 'Accepted') AS ProposalsAccepted,
       (SELECT COUNT(*) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID AND a.Status = 'Active')    AS ActiveProjects,
       (SELECT COUNT(*) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID AND a.Status = 'Completed') AS CompletedProjects,
       (SELECT ISNULL(SUM(a.AmountPaid), 0) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID)        AS TotalEarned,
       (SELECT COUNT(*) FROM Portfolio po WHERE po.FreelancerID = f.FreelancerID AND po.Status = 'Published') AS PublishedPortfolioItems
FROM Freelancer f;
GO
CREATE OR ALTER VIEW vw_ClientProjectSummary
AS
SELECT c.ClientID, c.ClientName, c.Organization, c.Country,
       COUNT(p.ProjectID)                                         AS TotalProjects,
       SUM(CASE WHEN p.Status = 'Open'        THEN 1 ELSE 0 END)  AS OpenProjects,
       SUM(CASE WHEN p.Status = 'In Progress' THEN 1 ELSE 0 END)  AS InProgressProjects,
       SUM(CASE WHEN p.Status = 'Completed'   THEN 1 ELSE 0 END)  AS CompletedProjects,
       SUM(CASE WHEN p.Status = 'Cancelled'   THEN 1 ELSE 0 END)  AS CancelledProjects,
       ISNULL(SUM(p.Budget), 0)                                   AS TotalBudget,
       dbo.fn_ClientTotalSpend(c.ClientID)                        AS TotalPaid
FROM Client c
LEFT JOIN Project p ON p.ClientID = c.ClientID
GROUP BY c.ClientID, c.ClientName, c.Organization, c.Country;
GO
CREATE OR ALTER VIEW vw_ProjectPaymentSummary
AS
SELECT a.AssignmentID, p.ProjectID, p.Title AS ProjectTitle, c.ClientName,
       f.FirstName + ' ' + f.LastName AS FreelancerName,
       a.Status AS AssignmentStatus,
       a.AgreedAmount, a.AmountPaid, a.OutstandingAmount,
       dbo.fn_PlatformFee(a.AgreedAmount) AS PlatformFee,
       (SELECT COUNT(*) FROM Payment x WHERE x.AssignmentID = a.AssignmentID AND x.Status = 'Pending') AS PendingPayments,
       (SELECT COUNT(*) FROM Payment x WHERE x.AssignmentID = a.AssignmentID AND x.Status = 'Failed')  AS FailedPayments,
       (SELECT MAX(x.PaymentDate) FROM Payment x WHERE x.AssignmentID = a.AssignmentID)               AS LastPaymentDate
FROM Assignment a
JOIN Project    p ON p.ProjectID    = a.ProjectID
JOIN Client     c ON c.ClientID     = p.ClientID
JOIN Freelancer f ON f.FreelancerID = a.FreelancerID;
GO
CREATE OR ALTER VIEW vw_AIServiceReport
AS
SELECT s.ServiceID, s.ServiceName, cat.CategoryName, s.BasePrice, s.StandardDeliveryDays,
       COUNT(fs.FreelancerID)                               AS FreelancersOffering,
       SUM(CASE WHEN fs.IsAvailable = 1 THEN 1 ELSE 0 END)  AS CurrentlyAvailable,
       MIN(fs.CustomRate)                                   AS LowestRate,
       MAX(fs.CustomRate)                                   AS HighestRate,
       CAST(AVG(fs.CustomRate) AS DECIMAL(10,2))            AS AverageRate
FROM AI_Service s
JOIN AI_Category cat           ON cat.CategoryID = s.CategoryID
LEFT JOIN Freelancer_Service fs ON fs.ServiceID  = s.ServiceID
GROUP BY s.ServiceID, s.ServiceName, cat.CategoryName, s.BasePrice, s.StandardDeliveryDays;
GO
CREATE OR ALTER VIEW vw_FreelancerPublicProfile
AS
SELECT f.FreelancerID, f.FirstName, f.LastName, f.Email, f.Headline, f.Country,
       f.HourlyRate, f.ExperienceYears, f.Availability, f.JoinedDate, f.AvgRating,
       (SELECT STRING_AGG(sk.SkillName, ', ')
        FROM Freelancer_Skill fs JOIN AI_Skill sk ON sk.SkillID = fs.SkillID
        WHERE fs.FreelancerID = f.FreelancerID)                                 AS Skills,
       (SELECT COUNT(*) FROM Portfolio po
        WHERE po.FreelancerID = f.FreelancerID AND po.Status = 'Published')     AS PublishedItems
FROM Freelancer f;
GO

-- Stored procedures
CREATE OR ALTER PROCEDURE sp_RegisterProject
    @ClientID INT, @CategoryID INT, @Title NVARCHAR(150), @Description NVARCHAR(MAX),
    @Budget DECIMAL(10,2), @Deadline DATE,
    @SkillIDs NVARCHAR(200) = NULL, @MinLevel NVARCHAR(20) = 'Intermediate',
    @NewProjectID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Deadline < CAST(GETDATE() AS DATE)
        THROW 50011, 'Deadline cannot be in the past.', 1;

    BEGIN TRANSACTION;
        INSERT INTO Project (ClientID, CategoryID, Title, Description, Budget, Deadline)
        VALUES (@ClientID, @CategoryID, @Title, @Description, @Budget, @Deadline);
        SET @NewProjectID = SCOPE_IDENTITY();

        INSERT INTO Project_Requirement (ProjectID, SkillID, MinProficiency, MinExperience)
        SELECT DISTINCT @NewProjectID, CAST(value AS INT), @MinLevel, 1
        FROM STRING_SPLIT(@SkillIDs, ',')
        WHERE TRIM(value) <> '';
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE sp_AcceptProposal
    @ProposalID INT, @NewAssignmentID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Proposal pr JOIN Project p ON p.ProjectID = pr.ProjectID
                   WHERE pr.ProposalID = @ProposalID AND pr.Status = 'Submitted' AND p.Status = 'Open')
        THROW 50020, 'This proposal cannot be accepted (not Submitted, or project not Open).', 1;

    INSERT INTO Assignment (ProjectID, FreelancerID, ProposalID, AgreedAmount)
    SELECT ProjectID, FreelancerID, ProposalID, BidAmount
    FROM Proposal WHERE ProposalID = @ProposalID;

    SET @NewAssignmentID = SCOPE_IDENTITY();
END;
GO
CREATE OR ALTER PROCEDURE sp_RecordPayment
    @AssignmentID INT, @Amount DECIMAL(10,2),
    @PaymentType NVARCHAR(20) = 'Milestone', @PaymentMethod NVARCHAR(30) = 'Bank Transfer',
    @Status NVARCHAR(20) = 'Paid'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Outstanding DECIMAL(10,2) =
        (SELECT OutstandingAmount FROM Assignment WHERE AssignmentID = @AssignmentID AND Status = 'Active');

    IF @Outstanding IS NULL
        THROW 50030, 'Assignment not found or not Active.', 1;
    IF @Status = 'Paid' AND @Amount > @Outstanding
        THROW 50031, 'Payment is larger than the amount still owed.', 1;

    BEGIN TRANSACTION;
        INSERT INTO Payment (AssignmentID, Amount, PaymentType, PaymentMethod, Status, PaymentDate)
        VALUES (@AssignmentID, @Amount, @PaymentType, @PaymentMethod, @Status,
                IIF(@Status = 'Paid', CAST(GETDATE() AS DATE), NULL));

        IF @PaymentType = 'Final'
           AND (SELECT OutstandingAmount FROM Assignment WHERE AssignmentID = @AssignmentID) = 0
            UPDATE Assignment SET Status = 'Completed' WHERE AssignmentID = @AssignmentID;
    COMMIT;

    SELECT * FROM vw_ProjectPaymentSummary WHERE AssignmentID = @AssignmentID;
END;
GO
CREATE OR ALTER PROCEDURE sp_FindFreelancersBySkill
    @SkillName NVARCHAR(100), @MinLevel NVARCHAR(20) = 'Beginner',
    @MaxHourlyRate DECIMAL(10,2) = NULL, @OnlyAvailable BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT f.FreelancerID, f.FirstName + ' ' + f.LastName AS FreelancerName,
           f.Country, f.HourlyRate, f.Availability, f.AvgRating,
           sk.SkillName, fs.ProficiencyLevel, fs.YearsOfExperience, fs.IsVerified
    FROM Freelancer f
    JOIN Freelancer_Skill fs ON fs.FreelancerID = f.FreelancerID
    JOIN AI_Skill sk         ON sk.SkillID      = fs.SkillID
    WHERE sk.SkillName LIKE '%' + @SkillName + '%'
      AND dbo.fn_ProficiencyRank(fs.ProficiencyLevel) >= dbo.fn_ProficiencyRank(@MinLevel)
      AND (@MaxHourlyRate IS NULL OR f.HourlyRate <= @MaxHourlyRate)
      AND (@OnlyAvailable = 0 OR f.Availability = 'Available')
    ORDER BY dbo.fn_ProficiencyRank(fs.ProficiencyLevel) DESC, f.AvgRating DESC, f.HourlyRate;
END;
GO
CREATE OR ALTER PROCEDURE sp_RegisterFreelancerAccount
    @FirstName NVARCHAR(50), @LastName NVARCHAR(50), @Email NVARCHAR(100),
    @Country NVARCHAR(50), @HourlyRate DECIMAL(10,2), @Experience INT = 0,
    @Headline NVARCHAR(150) = NULL, @AuthProvider NVARCHAR(20) = 'Google',
    @Password VARCHAR(100) = NULL, @NewFreelancerID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF EXISTS (SELECT 1 FROM UserAccount WHERE Email = @Email)
        THROW 50040, 'An account with this email already exists.', 1;

    BEGIN TRANSACTION;
        INSERT INTO Freelancer (FirstName, LastName, Email, Headline, Country, HourlyRate, ExperienceYears)
        VALUES (@FirstName, @LastName, @Email, @Headline, @Country, @HourlyRate, @Experience);
        SET @NewFreelancerID = SCOPE_IDENTITY();

        INSERT INTO UserAccount (Email, AccountRole, AuthProvider, PasswordHash, FreelancerID)
        VALUES (@Email, 'Freelancer', @AuthProvider,
                IIF(@Password IS NULL, NULL, HASHBYTES('SHA2_256', @Password)), @NewFreelancerID);
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE sp_AddPortfolioItem
    @FreelancerID INT, @CategoryID INT, @Title NVARCHAR(150), @Description NVARCHAR(500),
    @ToolsUsed NVARCHAR(200) = NULL, @ProjectURL NVARCHAR(255) = NULL, @Status NVARCHAR(20) = 'Published'
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Portfolio (FreelancerID, CategoryID, Title, Description, ToolsUsed, ProjectURL, Status)
    VALUES (@FreelancerID, @CategoryID, @Title, @Description, @ToolsUsed, @ProjectURL, @Status);
    SELECT SCOPE_IDENTITY() AS NewPortfolioID;
END;
GO
CREATE OR ALTER PROCEDURE sp_FreelancerReport
    @FreelancerID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM vw_FreelancerProjectSummary WHERE FreelancerID = @FreelancerID;

    SELECT sk.SkillName, c.CategoryName, fs.ProficiencyLevel, fs.YearsOfExperience, fs.IsVerified
    FROM Freelancer_Skill fs
    JOIN AI_Skill sk   ON sk.SkillID = fs.SkillID
    JOIN AI_Category c ON c.CategoryID = sk.CategoryID
    WHERE fs.FreelancerID = @FreelancerID;

    SELECT Title, Status, PublishedDate, ToolsUsed, ProjectURL
    FROM Portfolio WHERE FreelancerID = @FreelancerID ORDER BY PublishedDate DESC;

    SELECT p.Title, a.Status, a.AgreedAmount, a.AmountPaid, a.OutstandingAmount, a.StartDate, a.EndDate
    FROM Assignment a JOIN Project p ON p.ProjectID = a.ProjectID
    WHERE a.FreelancerID = @FreelancerID ORDER BY a.StartDate DESC;
END;
GO
CREATE OR ALTER PROCEDURE sp_RevenueReport
    @FromDate DATE = '2026-12-01', @ToDate DATE = '2027-12-31'
AS
BEGIN
    SET NOCOUNT ON;
    SELECT FORMAT(pay.PaymentDate, 'yyyy-MM')   AS [Month],
           cat.CategoryName,
           COUNT(*)                             AS Payments,
           SUM(pay.Amount)                      AS Revenue,
           SUM(dbo.fn_PlatformFee(pay.Amount))  AS PlatformCommission
    FROM Payment pay
    JOIN Assignment a    ON a.AssignmentID = pay.AssignmentID
    JOIN Project p       ON p.ProjectID    = a.ProjectID
    JOIN AI_Category cat ON cat.CategoryID = p.CategoryID
    WHERE pay.Status = 'Paid' AND pay.PaymentDate BETWEEN @FromDate AND @ToDate
    GROUP BY FORMAT(pay.PaymentDate, 'yyyy-MM'), cat.CategoryName
    ORDER BY [Month], Revenue DESC;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE FreelanceDB;
GO

-- AI_Category
INSERT INTO AI_Category (CategoryName, Description) VALUES
(N'Machine Learning', N'Predictive modeling, classification, and regression algorithms'),
(N'Deep Learning', N'Neural networks, CNNs, RNNs, and complex pattern recognition'),
(N'Natural Language Processing', N'Text analysis, sentiment detection, and language translation'),
(N'Computer Vision', N'Image recognition, object detection, and video processing'),
(N'Generative AI', N'Large language models, prompt engineering, and AI image/text generation'),
(N'Data Analytics', N'Data cleaning, statistical modeling, and business intelligence dashboards'),
(N'Reinforcement Learning', N'Autonomous agents, game AI, and decision-making systems'),
(N'Speech Recognition', N'Voice-to-text, audio processing, and virtual voice assistants'),
(N'AI Ethics & Security', N'Model auditing, bias detection, and adversarial defense'),
(N'Robotics & Automation', N'AI integration for physical robotics and automated workflows');
GO

-- AI_Skill
INSERT INTO AI_Skill (SkillName, CategoryID, Description) VALUES
(N'Scikit-learn Modeling', 1, N'Classical ML models using scikit-learn'),
(N'Time Series Forecasting', 1, N'ARIMA, Prophet and LSTM based forecasting'),
(N'Convolutional Neural Networks', 2, N'Designing and training CNN architectures'),
(N'PyTorch', 2, N'Deep learning model development in PyTorch'),
(N'Text Classification', 3, N'Sentiment, topic and intent classification'),
(N'LLM Fine-tuning', 5, N'Fine-tuning large language models on custom data'),
(N'Prompt Engineering & RAG', 5, N'Prompt design and retrieval-augmented generation'),
(N'Object Detection', 4, N'YOLO / Faster R-CNN style detection systems'),
(N'Medical Image Analysis', 4, N'Radiology and pathology image modeling'),
(N'Data Visualization & BI', 6, N'Dashboards using Power BI, Tableau or Plotly'),
(N'Speech-to-Text', 8, N'ASR pipelines and audio preprocessing'),
(N'Reinforcement Learning Agents', 7, N'Policy-gradient and Q-learning agents'),
(N'Model Bias Auditing', 9, N'Fairness metrics and bias detection'),
(N'Robot Path Planning', 10, N'Route and motion planning for robots'),
(N'SQL & Data Cleaning', 6, N'Data wrangling and quality assurance');
GO

-- Freelancer
INSERT INTO Freelancer (FirstName, LastName, Email, Headline, Country, HourlyRate, ExperienceYears, Availability, JoinedDate) VALUES
(N'Minho', N'Park', N'minho.park@gmail.com', N'ML engineer for churn, credit and demand models', N'South Korea', 55.00, 7, N'Available', N'2026-12-01'),
(N'Jia', N'Lin', N'jia.lin@gmail.com', N'Computer vision and CNN specialist', N'China', 60.00, 8, N'Busy', N'2026-12-01'),
(N'Linh', N'Nguyen', N'linh.nguyen@gmail.com', N'NLP engineer - sentiment and chatbots', N'Vietnam', 40.00, 5, N'Available', N'2026-12-01'),
(N'Arif', N'Santoso', N'arif.santoso@gmail.com', N'Prompt engineer building RAG assistants', N'Indonesia', 35.00, 4, N'Available', N'2026-12-01'),
(N'Nadia', N'Tan', N'nadia.tan@gmail.com', N'Forecasting and BI dashboard consultant', N'Singapore', 70.00, 9, N'Busy', N'2026-12-01'),
(N'Tariq', N'Mansour', N'tariq.mansour@gmail.com', N'Industrial object detection developer', N'Egypt', 45.00, 6, N'Busy', N'2026-12-01'),
(N'Layla', N'Haddad', N'layla.haddad@gmail.com', N'Medical imaging and agri-vision researcher', N'Jordan', 50.00, 6, N'Available', N'2026-12-01'),
(N'Darius', N'Rostami', N'darius.rostami@gmail.com', N'Reinforcement learning for robotics', N'Canada', 75.00, 10, N'Busy', N'2026-12-01'),
(N'Amina', N'Al-Noor', N'amina.alnoor@gmail.com', N'Responsible AI and fairness auditor', N'UAE', 48.00, 4, N'Available', N'2026-12-01'),
(N'Timur', N'Bekov', N'timur.bekov@gmail.com', N'Speech recognition engineer', N'Kazakhstan', 42.00, 6, N'Available', N'2026-12-01'),
(N'Kofi', N'Mensah', N'kofi.mensah@gmail.com', N'Data scientist - time series and regression', N'Ghana', 38.00, 5, N'Available', N'2026-12-01'),
(N'Zuri', N'Okafor', N'zuri.okafor@gmail.com', N'LLM fine-tuning and copywriting AI', N'Nigeria', 36.00, 4, N'Unavailable', N'2026-12-01'),
(N'Henrik', N'Lind', N'henrik.lind@gmail.com', N'Deep learning researcher, PyTorch and CNNs', N'Sweden', 80.00, 11, N'Available', N'2026-12-03'),
(N'Clara', N'Moreau', N'clara.moreau@gmail.com', N'Multilingual NLP and RAG engineer', N'France', 65.00, 7, N'Available', N'2026-12-03'),
(N'Mateo', N'Silva', N'mateo.silva@gmail.com', N'Analytics engineer - SQL, Power BI, Plotly', N'Brazil', 40.00, 5, N'Available', N'2026-12-03'),
(N'Lukas', N'Novak', N'lukas.novak@gmail.com', N'Vision systems for factories and warehouses', N'Czech Republic', 52.00, 6, N'Available', N'2026-12-04'),
(N'Sofia', N'Conti', N'sofia.conti@gmail.com', N'Generative AI engineer - LLM fine-tuning', N'Italy', 58.00, 6, N'Available', N'2026-12-04'),
(N'Eleni', N'Pappas', N'eleni.pappas@gmail.com', N'ML auditor focused on bias and explainability', N'Greece', 46.00, 4, N'Available', N'2026-12-04'),
(N'Bram', N'De Vries', N'bram.devries@gmail.com', N'RL and motion planning for autonomous robots', N'Netherlands', 72.00, 9, N'Available', N'2026-12-05'),
(N'Maja', N'Kowalska', N'maja.kowalska@gmail.com', N'Forecasting and fraud detection modeler', N'Poland', 44.00, 5, N'Available', N'2026-12-05'),
(N'Kenji', N'Sato', N'kenji.sato@gmail.com', N'Speech AI and audio deep learning', N'Japan', 68.00, 8, N'Available', N'2026-12-05'),
(N'Hana', N'Takahashi', N'hana.takahashi@gmail.com', N'Junior medical image analyst', N'Japan', 50.00, 3, N'Available', N'2026-12-05');
GO

-- Client
INSERT INTO Client (ClientName, Email, Organization, ContactNo, City, Country, CreatedDate) VALUES
(N'Amara Diallo', N'amara.diallo@dakarecom.com', N'Dakar E-Commerce Group', N'+221-33-555-0101', N'Dakar', N'Senegal', N'2026-12-01'),
(N'Tariro Moyo', N'tariro.moyo@hararagritech.com', N'Harare AgriTech', N'+263-24-555-0102', N'Harare', N'Zimbabwe', N'2026-12-01'),
(N'Youssef Benali', N'youssef.benali@casamfg.com', N'Casablanca Manufacturing', N'+212-52-555-0103', N'Casablanca', N'Morocco', N'2026-12-01'),
(N'Camila Reyes', N'camila.reyes@bogotahealth.com', N'Bogota HealthLab', N'+57-1-555-0104', N'Bogota', N'Colombia', N'2026-12-01'),
(N'Diego Vargas', N'diego.vargas@andesfinancial.com', N'Andes Financial', N'+51-1-555-0105', N'Lima', N'Peru', N'2026-12-02'),
(N'Valentina Cruz', N'valentina.cruz@manilamedia.com', N'Manila Media House', N'+63-2-555-0106', N'Manila', N'Philippines', N'2026-12-02'),
(N'Andre Baptiste', N'andre.baptiste@baptisteretail.com', N'Baptiste Retail Group', N'+351-21-555-0107', N'Lisbon', N'Portugal', N'2026-12-02'),
(N'Rafael Costa', N'rafael.costa@portologistics.com', N'Porto Logistics', N'+351-22-555-0108', N'Porto', N'Portugal', N'2026-12-02'),
(N'Kasun Perera', N'kasun.perera@lankatelecom.lk', N'Lanka Telecom Solutions', N'+94-11-555-0109', N'Colombo', N'Sri Lanka', N'2026-12-02'),
(N'Kavindi Silva', N'kavindi.silva@ceyloncc.lk', N'Ceylon Contact Centers', N'+94-81-555-0110', N'Kandy', N'Sri Lanka', N'2026-12-02'),
(N'Sahan Jayawardena', N'sahan.jayawardena@serendibins.lk', N'Serendib Insurance', N'+94-11-555-0111', N'Colombo', N'Sri Lanka', N'2026-12-03'),
(N'Tharushi Fernando', N'tharushi.fernando@galleecotours.lk', N'Galle Eco Tours', N'+94-91-555-0112', N'Galle', N'Sri Lanka', N'2026-12-03'),
(N'Dinuka Bandara', N'dinuka.bandara@kandysmartagro.lk', N'Kandy Smart Agro', N'+94-81-555-0113', N'Kandy', N'Sri Lanka', N'2026-12-03'),
(N'Nethmi Wickramasinghe', N'nethmi.w@lotusedtech.lk', N'Lotus EdTech', N'+94-11-555-0114', N'Colombo', N'Sri Lanka', N'2026-12-04'),
(N'Sandun Karunaratne', N'sandun.k@negombofish.lk', N'Negombo Fisheries Co-op', N'+94-31-555-0115', N'Negombo', N'Sri Lanka', N'2026-12-04'),
(N'Hiruni Rajapaksa', N'hiruni.r@jaffnahealth.lk', N'Jaffna Health Network', N'+94-21-555-0116', N'Jaffna', N'Sri Lanka', N'2026-12-04'),
(N'Ravindu Dissanayake', N'ravindu.d@mataralogistics.lk', N'Matara Logistics Hub', N'+94-41-555-0117', N'Matara', N'Sri Lanka', N'2026-12-05'),
(N'Chamodi Gunasekara', N'chamodi.g@kurutextiles.lk', N'Kurunegala Textiles', N'+94-37-555-0118', N'Kurunegala', N'Sri Lanka', N'2026-12-05');
GO

-- AdminStaff
INSERT INTO AdminStaff (FullName, Email, Role, CreatedDate) VALUES
(N'Nethuli Fernando', N'nethuli.fernando@neuralgig.com', N'Administrator', N'2026-11-30'),
(N'Sashen Liyanage', N'sashen.liyanage@neuralgig.com', N'Administrator', N'2026-11-30'),
(N'Tashma Wenalya', N'tashma.wenalya@neuralgig.com', N'Administrator', N'2026-11-30'),
(N'Minon Meedeniya', N'minon.meedeniya@neuralgig.com', N'Administrator', N'2026-11-30'),
(N'Sandes Gunathilake', N'sandes.gunathilake@neuralgig.com', N'Administrator', N'2026-11-30'),
(N'Sonali Niroshini', N'sonali.niroshini@neuralgig.com', N'Administrator', N'2026-11-30');
GO

-- AI_Service
INSERT INTO AI_Service (CategoryID, ServiceName, Description, BasePrice, StandardDeliveryDays) VALUES
(5, N'Custom Chatbot Development', N'RAG-based or API-driven chatbot for support and sales', 1200.00, 14),
(1, N'Predictive Model Development', N'End-to-end predictive model with evaluation report', 1500.00, 21),
(4, N'Image Classification System', N'Trained image classifier with deployment-ready API', 2200.00, 28),
(3, N'Sentiment Analysis Pipeline', N'Text sentiment pipeline for news, reviews or social media', 900.00, 10),
(6, N'Sales Forecasting Dashboard', N'Time-series forecast with interactive BI dashboard', 1700.00, 18),
(2, N'Medical Image CNN Prototype', N'Deep learning prototype for radiology image screening', 4000.00, 35),
(8, N'Speech Transcription Tool', N'Speech-to-text pipeline for call recordings', 2400.00, 30),
(5, N'LLM Fine-tuning', N'Fine-tune an LLM on brand or domain data', 1800.00, 20),
(9, N'AI Bias Audit', N'Fairness and bias evaluation of an existing ML model', 1100.00, 14),
(10, N'Warehouse Route Optimization', N'AI-driven route optimisation for picker robots', 4800.00, 40);
GO

-- Freelancer_Skill
INSERT INTO Freelancer_Skill (FreelancerID, SkillID, ProficiencyLevel, YearsOfExperience, IsVerified) VALUES
(1, 1, N'Expert', 5.0, 1),
(1, 2, N'Advanced', 3.5, 1),
(1, 15, N'Advanced', 3.0, 1),
(2, 3, N'Expert', 5.5, 1),
(2, 9, N'Advanced', 3.0, 1),
(2, 4, N'Advanced', 4.0, 1),
(3, 5, N'Expert', 4.5, 1),
(3, 6, N'Advanced', 2.5, 0),
(3, 7, N'Advanced', 2.0, 1),
(4, 7, N'Expert', 3.5, 1),
(4, 6, N'Intermediate', 1.5, 0),
(5, 10, N'Expert', 6.0, 1),
(5, 15, N'Expert', 6.0, 1),
(5, 2, N'Advanced', 3.0, 1),
(6, 8, N'Advanced', 4.0, 1),
(6, 3, N'Intermediate', 2.0, 0),
(7, 9, N'Expert', 5.0, 1),
(7, 3, N'Advanced', 3.5, 1),
(8, 12, N'Expert', 4.5, 1),
(8, 14, N'Advanced', 3.0, 1),
(9, 13, N'Advanced', 2.5, 1),
(9, 1, N'Intermediate', 1.5, 0),
(10, 11, N'Expert', 5.0, 1),
(10, 4, N'Intermediate', 2.0, 0),
(11, 2, N'Advanced', 3.5, 1),
(11, 1, N'Expert', 4.5, 1),
(12, 6, N'Expert', 3.5, 1),
(12, 5, N'Advanced', 3.0, 1),
(12, 7, N'Advanced', 2.5, 0),
(13, 4, N'Expert', 8.0, 1),
(13, 3, N'Expert', 7.0, 1),
(14, 5, N'Expert', 5.0, 1),
(14, 7, N'Advanced', 3.0, 1),
(15, 10, N'Advanced', 4.0, 1),
(15, 15, N'Expert', 5.0, 1),
(16, 8, N'Advanced', 4.0, 1),
(16, 14, N'Intermediate', 2.0, 0),
(17, 6, N'Expert', 4.0, 1),
(17, 7, N'Expert', 4.0, 1),
(18, 13, N'Advanced', 3.0, 1),
(18, 1, N'Advanced', 3.0, 0),
(19, 12, N'Expert', 6.0, 1),
(19, 14, N'Expert', 5.0, 1),
(20, 2, N'Advanced', 4.0, 1),
(20, 1, N'Advanced', 4.0, 1),
(21, 11, N'Expert', 6.0, 1),
(21, 4, N'Advanced', 5.0, 1),
(22, 9, N'Intermediate', 2.0, 0),
(22, 3, N'Intermediate', 2.0, 0);
GO

-- Freelancer_Service
INSERT INTO Freelancer_Service (FreelancerID, ServiceID, CustomRate, DeliveryDays, IsAvailable) VALUES
(1, 2, 1450.00, 20, 1),
(1, 5, 1650.00, 18, 1),
(2, 3, 2300.00, 28, 1),
(2, 6, 4100.00, 35, 1),
(3, 4, 850.00, 10, 1),
(3, 1, 1250.00, 14, 1),
(4, 1, 1150.00, 12, 1),
(4, 8, 1900.00, 21, 1),
(5, 5, 1750.00, 16, 1),
(5, 2, 1550.00, 22, 1),
(6, 3, 2100.00, 26, 1),
(7, 6, 3900.00, 32, 1),
(8, 10, 5000.00, 42, 1),
(9, 9, 1100.00, 14, 1),
(10, 7, 2500.00, 30, 1),
(11, 2, 1500.00, 20, 1),
(12, 8, 1800.00, 18, 0),
(12, 1, 1300.00, 15, 0),
(13, 6, 4300.00, 30, 1),
(13, 3, 2400.00, 25, 1),
(14, 4, 950.00, 9, 1),
(14, 1, 1350.00, 12, 1),
(15, 5, 1600.00, 15, 1),
(16, 3, 2000.00, 24, 1),
(16, 10, 4600.00, 38, 1),
(17, 8, 2000.00, 18, 1),
(17, 1, 1400.00, 12, 1),
(18, 9, 1000.00, 12, 1),
(19, 10, 5200.00, 36, 1),
(20, 5, 1550.00, 16, 1),
(20, 2, 1400.00, 18, 1),
(21, 7, 2600.00, 25, 1),
(22, 6, 3800.00, 40, 1),
(22, 3, 1900.00, 30, 1);
GO

-- Project
INSERT INTO Project (ClientID, CategoryID, Title, Description, Budget, PostedDate, Deadline, Status) VALUES
(1, 5, N'Custom Customer Support Chatbot', N'Build a RAG-based chatbot using an LLM API for e-commerce support.', 1200.00, N'2027-01-05', N'2027-02-20', N'Open'),
(3, 4, N'Automated Defect Detection on Assembly Line', N'Computer vision model to spot manufacturing defects from camera feeds.', 3500.00, N'2027-01-06', N'2027-03-20', N'In Progress'),
(9, 1, N'Customer Churn Prediction Model', N'Predict telecom customer churn using historical usage and billing data.', 1500.00, N'2027-01-10', N'2027-02-25', N'Open'),
(5, 3, N'Financial News Sentiment Analyzer', N'Scrape daily market news and classify sentiment for trading signals.', 950.00, N'2026-12-07', N'2027-01-10', N'Completed'),
(7, 6, N'Retail Sales Forecasting Dashboard', N'Time-series forecasting for Q1 inventory planning across 50 stores.', 1800.00, N'2027-01-08', N'2027-03-05', N'In Progress'),
(4, 2, N'Medical X-Ray Classification Prototype', N'Deep learning CNN model to assist radiologists in flagging anomalies.', 4200.00, N'2027-01-10', N'2027-04-01', N'In Progress'),
(10, 8, N'Sinhala & English Voice Transcription Tool', N'Speech-to-text pipeline tailored for local call centre recordings.', 2500.00, N'2027-01-12', N'2027-03-15', N'Open'),
(6, 5, N'Automated Marketing Copy Generator', N'Fine-tune an LLM to generate SEO product descriptions in brand voice.', 800.00, N'2026-12-08', N'2027-01-08', N'Completed'),
(8, 10, N'Warehouse Path Optimization AI', N'Optimise autonomous picker robot routes to reduce fulfilment time.', 5000.00, N'2027-01-15', N'2027-04-30', N'In Progress'),
(5, 9, N'Loan Approval Bias Audit', N'Evaluate an existing loan-approval ML model for demographic fairness.', 1100.00, N'2026-12-10', N'2027-01-10', N'Cancelled'),
(2, 4, N'Crop Disease Detection from Leaf Images', N'Classify common crop diseases from smartphone photos taken in the field.', 2000.00, N'2026-12-02', N'2027-01-15', N'Completed'),
(1, 1, N'Demand Forecasting Model', N'Forecast weekly product demand to reduce stock-outs.', 1300.00, N'2026-12-02', N'2027-01-10', N'Completed'),
(5, 1, N'Loan Default Prediction Model', N'Gradient-boosted model to predict probability of loan default.', 1600.00, N'2026-12-03', N'2027-01-20', N'Completed'),
(11, 1, N'Insurance Claim Fraud Detection', N'Flag suspicious motor insurance claims using claim history and garage data.', 2800.00, N'2027-01-14', N'2027-03-31', N'Open'),
(13, 4, N'Tea Leaf Quality Grading with Vision', N'Grade plucked tea leaves from conveyor camera images.', 2600.00, N'2027-01-16', N'2027-04-15', N'Open'),
(14, 5, N'Sinhala Tutor Chatbot for Students', N'RAG chatbot that answers O/L science questions in Sinhala and English.', 1900.00, N'2027-01-18', N'2027-03-20', N'Open'),
(16, 1, N'Patient No-Show Prediction', N'Predict missed clinic appointments and show results on a dashboard.', 1400.00, N'2027-01-20', N'2027-03-10', N'Open');
GO

-- Project_Requirement
INSERT INTO Project_Requirement (ProjectID, SkillID, Description, MinProficiency, MinExperience, IsMandatory) VALUES
(1, 7, N'RAG pipeline design', N'Advanced', 2.0, 1),
(1, 6, N'LLM API integration', N'Intermediate', 1.0, 0),
(2, 8, N'Defect detection from video', N'Advanced', 3.0, 1),
(2, 3, N'CNN models', N'Intermediate', 2.0, 1),
(3, 1, N'Churn classification', N'Advanced', 3.0, 1),
(3, 15, N'Data cleaning', N'Intermediate', 2.0, 0),
(4, 5, N'Sentiment classification', N'Advanced', 3.0, 1),
(5, 2, N'Time series forecasting', N'Advanced', 3.0, 1),
(5, 10, N'Dashboard development', N'Advanced', 3.0, 1),
(6, 9, N'Medical image analysis', N'Advanced', 4.0, 1),
(6, 3, N'CNN models', N'Advanced', 3.0, 1),
(7, 11, N'Speech-to-text pipeline', N'Expert', 4.0, 1),
(8, 6, N'LLM fine-tuning', N'Advanced', 2.0, 1),
(8, 7, N'Prompt engineering', N'Intermediate', 2.0, 0),
(9, 12, N'Reinforcement learning agent', N'Expert', 4.0, 1),
(9, 14, N'Route planning', N'Advanced', 3.0, 1),
(10, 13, N'Fairness audit methodology', N'Advanced', 2.0, 1),
(11, 3, N'CNN-based plant disease detection', N'Intermediate', 2.0, 1),
(11, 8, N'Object detection', N'Intermediate', 2.0, 0),
(12, 2, N'Demand forecasting', N'Advanced', 3.0, 1),
(12, 1, N'Regression modeling', N'Intermediate', 2.0, 0),
(13, 1, N'Credit risk modeling', N'Advanced', 3.0, 1),
(14, 1, N'Fraud classification', N'Advanced', 3.0, 1),
(14, 15, N'Claims data cleaning', N'Intermediate', 2.0, 0),
(15, 8, N'Leaf defect detection', N'Advanced', 3.0, 1),
(15, 3, N'CNN grading model', N'Intermediate', 2.0, 1),
(16, 7, N'RAG over the school syllabus', N'Advanced', 2.0, 1),
(16, 6, N'Fine-tune a Sinhala LLM', N'Intermediate', 1.0, 0),
(17, 1, N'Classification model', N'Intermediate', 2.0, 1),
(17, 10, N'Clinic dashboard', N'Intermediate', 1.0, 0);
GO

DISABLE TRIGGER dbo.trg_Proposal_Validate ON dbo.Proposal;
GO
-- Proposal
INSERT INTO Proposal (ProjectID, FreelancerID, BidAmount, DeliveryDays, Message, Status, SubmittedDate) VALUES
(1, 3, 1150.00, 14, N'I have built several RAG support bots for retail.', N'Submitted', N'2027-01-06'),
(1, 4, 1200.00, 12, N'Strong experience in prompt engineering and RAG.', N'Submitted', N'2027-01-07'),
(1, 12, 1100.00, 15, N'Can deliver with a fine-tuned support model.', N'Submitted', N'2027-01-08'),
(2, 6, 3400.00, 40, N'Experienced in industrial defect detection.', N'Accepted', N'2027-01-07'),
(2, 2, 3600.00, 38, N'CNN specialist, can deliver on edge devices.', N'Rejected', N'2027-01-08'),
(3, 1, 1450.00, 21, N'Churn models are my speciality.', N'Submitted', N'2027-01-11'),
(3, 11, 1500.00, 20, N'Will include explainability report (SHAP).', N'Submitted', N'2027-01-12'),
(4, 3, 900.00, 10, N'NLP sentiment pipeline with daily scheduler.', N'Accepted', N'2026-12-08'),
(4, 12, 950.00, 12, N'Can include a news scraping module.', N'Rejected', N'2026-12-09'),
(5, 5, 1750.00, 30, N'Forecasting plus Power BI dashboard.', N'Accepted', N'2027-01-09'),
(5, 1, 1800.00, 28, N'Hierarchical forecasting across 50 stores.', N'Rejected', N'2027-01-10'),
(6, 2, 4100.00, 70, N'CNN prototype with Grad-CAM explanations.', N'Accepted', N'2027-01-11'),
(6, 7, 4200.00, 75, N'Medical imaging background, includes validation study.', N'Rejected', N'2027-01-12'),
(7, 10, 2400.00, 45, N'ASR specialist for call-centre audio.', N'Submitted', N'2027-01-13'),
(8, 12, 780.00, 14, N'Fine-tuned LLMs for marketing teams before.', N'Accepted', N'2026-12-09'),
(8, 4, 800.00, 12, N'Prompt and fine-tuning workflow included.', N'Rejected', N'2026-12-10'),
(9, 8, 4900.00, 90, N'RL agents for warehouse routing.', N'Accepted', N'2027-01-16'),
(10, 9, 1050.00, 20, N'Fairness audit with documented metrics.', N'Accepted', N'2026-12-11'),
(11, 7, 1900.00, 30, N'CNN classifier with mobile-ready model.', N'Accepted', N'2026-12-03'),
(11, 6, 1950.00, 32, N'Object detection approach for leaf images.', N'Rejected', N'2026-12-04'),
(12, 11, 1250.00, 25, N'Time-series and regression expertise.', N'Accepted', N'2026-12-03'),
(12, 5, 1300.00, 22, N'Can also provide BI dashboard.', N'Withdrawn', N'2026-12-04'),
(13, 1, 1550.00, 30, N'Gradient boosting for credit scoring.', N'Accepted', N'2026-12-04'),
(13, 9, 1600.00, 28, N'Will include fairness checks.', N'Rejected', N'2026-12-05'),
(7, 21, 2450.00, 40, N'Built Japanese and English ASR for contact centres.', N'Submitted', N'2027-01-14'),
(14, 20, 2700.00, 30, N'Fraud models with cost-sensitive learning.', N'Submitted', N'2027-01-15'),
(14, 1, 2800.00, 25, N'Gradient boosting plus a claims-cleaning pipeline.', N'Submitted', N'2027-01-15'),
(14, 18, 2650.00, 28, N'Includes a fairness check across customer groups.', N'Submitted', N'2027-01-16'),
(15, 16, 2500.00, 40, N'Conveyor vision systems are my daily work.', N'Submitted', N'2027-01-17'),
(15, 13, 2600.00, 35, N'Custom CNN with grading confidence scores.', N'Submitted', N'2027-01-18'),
(16, 17, 1850.00, 21, N'Bilingual RAG with a fine-tuned small model.', N'Submitted', N'2027-01-19'),
(16, 14, 1800.00, 25, N'Multilingual chatbot experience, incl. Sinhala.', N'Submitted', N'2027-01-19'),
(16, 4, 1700.00, 20, N'Fast RAG prototype in two weeks.', N'Submitted', N'2027-01-20'),
(17, 11, 1350.00, 20, N'Healthcare no-show models with SHAP report.', N'Submitted', N'2027-01-21'),
(17, 15, 1400.00, 18, N'Model plus Power BI clinic dashboard.', N'Submitted', N'2027-01-21');
GO

ENABLE TRIGGER dbo.trg_Proposal_Validate ON dbo.Proposal;
GO

-- Assignment
INSERT INTO Assignment (ProjectID, FreelancerID, ProposalID, AgreedAmount, StartDate, EndDate, Status) VALUES
(2, 6, 4, 3400.00, N'2027-01-09', NULL, N'Active'),
(4, 3, 8, 900.00, N'2026-12-10', N'2026-12-19', N'Completed'),
(5, 5, 10, 1750.00, N'2027-01-11', NULL, N'Active'),
(6, 2, 12, 4100.00, N'2027-01-13', NULL, N'Active'),
(8, 12, 15, 780.00, N'2026-12-11', N'2026-12-24', N'Completed'),
(9, 8, 17, 4900.00, N'2027-01-18', NULL, N'Active'),
(10, 9, 18, 1050.00, N'2026-12-13', N'2026-12-24', N'Cancelled'),
(11, 7, 19, 1900.00, N'2026-12-05', N'2027-01-05', N'Completed'),
(12, 11, 21, 1250.00, N'2026-12-05', N'2026-12-30', N'Completed'),
(13, 1, 23, 1550.00, N'2026-12-06', N'2027-01-14', N'Completed');
GO

-- Payment
INSERT INTO Payment (AssignmentID, Amount, PaymentType, PaymentMethod, Status, PaymentDate) VALUES
(1, 1700.00, N'Advance', N'Bank Transfer', N'Paid', N'2027-01-09'),
(1, 1700.00, N'Final', N'Bank Transfer', N'Pending', NULL),
(2, 450.00, N'Advance', N'PayPal', N'Paid', N'2026-12-10'),
(2, 450.00, N'Final', N'PayPal', N'Paid', N'2026-12-19'),
(3, 875.00, N'Advance', N'Card', N'Paid', N'2027-01-11'),
(3, 875.00, N'Final', N'Card', N'Pending', NULL),
(4, 2050.00, N'Advance', N'Bank Transfer', N'Paid', N'2027-01-13'),
(4, 2050.00, N'Final', N'Bank Transfer', N'Pending', NULL),
(5, 780.00, N'Final', N'PayPal', N'Paid', N'2026-12-24'),
(6, 2450.00, N'Advance', N'Bank Transfer', N'Paid', N'2027-01-18'),
(6, 2450.00, N'Final', N'Bank Transfer', N'Pending', NULL),
(7, 525.00, N'Advance', N'Card', N'Paid', N'2026-12-13'),
(7, 525.00, N'Final', N'Card', N'Failed', NULL),
(8, 950.00, N'Advance', N'Bank Transfer', N'Paid', N'2026-12-05'),
(8, 950.00, N'Final', N'Bank Transfer', N'Paid', N'2027-01-05'),
(9, 1250.00, N'Final', N'PayPal', N'Paid', N'2026-12-30'),
(10, 775.00, N'Advance', N'Card', N'Paid', N'2026-12-06'),
(10, 775.00, N'Final', N'Card', N'Paid', N'2027-01-14');
GO

-- Review
INSERT INTO Review (AssignmentID, ReviewerRole, Rating, Comments, ReviewDate) VALUES
(2, N'Client', 5, N'Sentiment analyzer delivered on time and very accurate.', N'2026-12-21'),
(2, N'Freelancer', 4, N'Clear requirements, though scope grew slightly.', N'2026-12-22'),
(5, N'Client', 4, N'Good marketing copy quality, minor tone edits needed.', N'2026-12-26'),
(5, N'Freelancer', 5, N'Prompt feedback and fast payment.', N'2026-12-27'),
(8, N'Client', 5, N'Excellent crop disease model, works well on field photos.', N'2027-01-07'),
(8, N'Freelancer', 4, N'Client was supportive but datasets arrived late.', N'2027-01-08'),
(9, N'Client', 4, N'Forecast accuracy met the target; documentation could be better.', N'2027-01-02'),
(9, N'Freelancer', 5, N'Very responsive client with clear goals.', N'2027-01-03'),
(10, N'Client', 5, N'Outstanding credit risk model and clear explanations.', N'2027-01-16'),
(10, N'Freelancer', 3, N'Requirements changed twice during the project.', N'2027-01-17');
GO

-- Complaint
INSERT INTO Complaint (ProjectID, ClientID, FreelancerID, Subject, Details, Status, HandledByAdminID, CreatedDate, ResolvedDate) VALUES
(2, 3, NULL, N'Delayed milestone report', N'Freelancer has not shared the weekly progress report for two weeks.', N'Under Review', 3, N'2027-01-28', NULL),
(4, NULL, 3, N'Scope creep requested', N'Client asked for additional dashboards beyond the agreed scope.', N'Resolved', 2, N'2026-12-14', N'2026-12-16'),
(5, NULL, 5, N'Second payment pending', N'Milestone payment has been pending for several days.', N'Open', NULL, N'2027-01-30', NULL),
(6, NULL, 2, N'Dataset access delay', N'Client has not yet provided access to the full X-ray dataset.', N'Under Review', 1, N'2027-01-27', NULL),
(8, 6, NULL, N'Tone mismatch in output', N'Generated copy did not match the brand voice guidelines.', N'Resolved', 4, N'2026-12-25', N'2026-12-27'),
(9, NULL, 8, N'Unclear route constraints', N'Warehouse layout constraints were not clearly documented.', N'Open', NULL, N'2027-01-31', NULL),
(10, NULL, 9, N'Project cancelled after advance', N'Project was cancelled right after the advance payment was made.', N'Resolved', 5, N'2026-12-25', N'2026-12-28'),
(10, 5, NULL, N'Refund of advance payment', N'Client requested a refund of the advance following the cancellation.', N'Dismissed', 5, N'2026-12-26', N'2026-12-29'),
(11, NULL, 7, N'Late final payment', N'Final payment arrived after the agreed date.', N'Resolved', 2, N'2027-01-06', N'2027-01-08'),
(13, 5, NULL, N'Documentation incomplete', N'Delivered model lacked complete documentation.', N'Resolved', 6, N'2027-01-18', N'2027-01-22');
GO

-- Portfolio
INSERT INTO Portfolio (FreelancerID, CategoryID, Title, Description, ToolsUsed, ProjectURL, PublishedDate, Status) VALUES
(1, 1, N'Telecom Churn Model with SHAP', N'XGBoost churn model with SHAP explanations for 2M subscribers.', N'Python, XGBoost, SHAP', N'https://portfolio.neuralgig.dev/minho/churn', N'2026-12-02', N'Published'),
(1, 1, N'Retail Demand Forecast', N'Weekly demand forecast cutting stock-outs by 18%.', N'Prophet, LightGBM', N'https://portfolio.neuralgig.dev/minho/demand', N'2026-12-08', N'Published'),
(2, 4, N'Edge Defect Detector', N'CNN running on Jetson Nano for PCB defect spotting.', N'PyTorch, TensorRT', N'https://portfolio.neuralgig.dev/jia/edge-defects', N'2026-12-03', N'Published'),
(3, 3, N'Market News Sentiment Feed', N'Daily sentiment scores for 400 listed companies.', N'Transformers, Airflow', N'https://portfolio.neuralgig.dev/linh/news-sentiment', N'2026-12-02', N'Published'),
(3, 5, N'Retail Support Bot', N'RAG assistant answering order and refund questions.', N'LangChain, FAISS', N'https://portfolio.neuralgig.dev/linh/support-bot', N'2026-12-12', N'Published'),
(4, 5, N'Policy Q&A Assistant', N'Retrieval assistant over 300 HR policy PDFs.', N'LlamaIndex, OpenSearch', N'https://portfolio.neuralgig.dev/arif/policy-qa', N'2026-12-04', N'Published'),
(5, 6, N'50-Store Sales Dashboard', N'Power BI dashboard with hierarchical forecasts.', N'Power BI, Python', N'https://portfolio.neuralgig.dev/nadia/sales-bi', N'2026-12-03', N'Published'),
(6, 4, N'Weld Seam Inspector', N'YOLO model that flags weld defects on video.', N'YOLOv8, OpenCV', N'https://portfolio.neuralgig.dev/tariq/weld', N'2026-12-05', N'Published'),
(7, 4, N'Leaf Disease Classifier', N'Mobile CNN for 12 crop diseases, 94% accuracy.', N'TensorFlow Lite', N'https://portfolio.neuralgig.dev/layla/leaf', N'2026-12-06', N'Published'),
(7, 2, N'Chest X-Ray Triage', N'Prototype that ranks X-rays by anomaly likelihood.', N'PyTorch, Grad-CAM', N'https://portfolio.neuralgig.dev/layla/xray', N'2026-12-15', N'Draft'),
(8, 7, N'Picker Robot Router', N'RL agent cutting warehouse travel by 22% in simulation.', N'Stable-Baselines3, ROS', N'https://portfolio.neuralgig.dev/darius/picker', N'2026-12-04', N'Published'),
(9, 9, N'Credit Model Fairness Audit', N'Bias audit report with equalised-odds metrics.', N'Fairlearn, AIF360', N'https://portfolio.neuralgig.dev/amina/fairness', N'2026-12-06', N'Published'),
(10, 8, N'Call Centre ASR', N'Speech-to-text for noisy call recordings.', N'Whisper, Kaldi', N'https://portfolio.neuralgig.dev/timur/asr', N'2026-12-05', N'Published'),
(11, 1, N'Demand Forecasting Toolkit', N'Reusable forecasting templates for SMEs.', N'statsmodels, Prophet', N'https://portfolio.neuralgig.dev/kofi/forecast', N'2026-12-07', N'Published'),
(12, 5, N'Brand Voice Copy Generator', N'Fine-tuned LLM writing SEO product copy.', N'LoRA, Hugging Face', N'https://portfolio.neuralgig.dev/zuri/copy', N'2026-12-06', N'Published'),
(13, 2, N'Satellite Image Segmenter', N'U-Net segmenting farmland from satellite tiles.', N'PyTorch, U-Net', N'https://portfolio.neuralgig.dev/henrik/segment', N'2026-12-05', N'Published'),
(13, 2, N'Radiology CNN Benchmark', N'Benchmarked 6 CNN backbones on public X-ray sets.', N'PyTorch, timm', N'https://portfolio.neuralgig.dev/henrik/benchmark', N'2026-12-14', N'Published'),
(14, 3, N'Multilingual Intent Classifier', N'Intent detection in French, English and Arabic.', N'XLM-R, FastAPI', N'https://portfolio.neuralgig.dev/clara/intents', N'2026-12-06', N'Published'),
(15, 6, N'Logistics KPI Dashboard', N'Delivery KPI dashboard on 5 years of shipments.', N'SQL Server, Power BI', N'https://portfolio.neuralgig.dev/mateo/kpi', N'2026-12-05', N'Published'),
(16, 4, N'Pallet Counter', N'Object detection that counts pallets in warehouse aisles.', N'YOLOv8', N'https://portfolio.neuralgig.dev/lukas/pallets', N'2026-12-07', N'Published'),
(17, 5, N'Legal Clause Summariser', N'Fine-tuned LLM summarising contract clauses.', N'QLoRA, Mistral', N'https://portfolio.neuralgig.dev/sofia/clauses', N'2026-12-06', N'Published'),
(17, 5, N'Recipe RAG Assistant', N'Chat assistant over a 10k recipe collection.', N'LangChain, Chroma', N'https://portfolio.neuralgig.dev/sofia/recipes', N'2026-12-16', N'Published'),
(18, 9, N'Hiring Model Bias Review', N'Fairness review of a CV screening model.', N'Fairlearn', N'https://portfolio.neuralgig.dev/eleni/hiring-bias', N'2026-12-08', N'Published'),
(19, 10, N'Autonomous Forklift Planner', N'Motion planner for forklifts in mixed traffic.', N'ROS2, RRT*', N'https://portfolio.neuralgig.dev/bram/forklift', N'2026-12-06', N'Published'),
(20, 1, N'Card Fraud Detector', N'Real-time card fraud scoring at 3 ms per transaction.', N'LightGBM, Kafka', N'https://portfolio.neuralgig.dev/maja/fraud', N'2026-12-07', N'Published'),
(21, 8, N'Japanese Meeting Transcriber', N'Speaker-labelled transcripts for meetings.', N'Whisper, pyannote', N'https://portfolio.neuralgig.dev/kenji/meetings', N'2026-12-06', N'Published'),
(22, 4, N'Skin Lesion Screener', N'Student project classifying skin lesion images.', N'Keras', N'https://portfolio.neuralgig.dev/hana/skin', N'2026-12-09', N'Draft');
GO

-- UserAccount
INSERT INTO UserAccount (Email, AccountRole, AuthProvider, PasswordHash, FreelancerID, ClientID, AdminID, CreatedDate) VALUES
(N'nethuli.fernando@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 1, N'2026-11-30'),
(N'sashen.liyanage@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 2, N'2026-11-30'),
(N'tashma.wenalya@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 3, N'2026-11-30'),
(N'minon.meedeniya@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 4, N'2026-11-30'),
(N'sandes.gunathilake@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 5, N'2026-11-30'),
(N'sonali.niroshini@neuralgig.com', N'Admin', N'Email', HASHBYTES('SHA2_256', 'Admin@2026'), NULL, NULL, 6, N'2026-11-30'),
(N'minho.park@gmail.com', N'Freelancer', N'Google', NULL, 1, NULL, NULL, N'2026-12-01'),
(N'jia.lin@gmail.com', N'Freelancer', N'Google', NULL, 2, NULL, NULL, N'2026-12-01'),
(N'linh.nguyen@gmail.com', N'Freelancer', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), 3, NULL, NULL, N'2026-12-01'),
(N'arif.santoso@gmail.com', N'Freelancer', N'Google', NULL, 4, NULL, NULL, N'2026-12-01'),
(N'nadia.tan@gmail.com', N'Freelancer', N'Google', NULL, 5, NULL, NULL, N'2026-12-01'),
(N'tariq.mansour@gmail.com', N'Freelancer', N'Google', NULL, 6, NULL, NULL, N'2026-12-01'),
(N'layla.haddad@gmail.com', N'Freelancer', N'Google', NULL, 7, NULL, NULL, N'2026-12-01'),
(N'darius.rostami@gmail.com', N'Freelancer', N'Google', NULL, 8, NULL, NULL, N'2026-12-01'),
(N'amina.alnoor@gmail.com', N'Freelancer', N'Google', NULL, 9, NULL, NULL, N'2026-12-01'),
(N'timur.bekov@gmail.com', N'Freelancer', N'Google', NULL, 10, NULL, NULL, N'2026-12-01'),
(N'kofi.mensah@gmail.com', N'Freelancer', N'Google', NULL, 11, NULL, NULL, N'2026-12-01'),
(N'zuri.okafor@gmail.com', N'Freelancer', N'Google', NULL, 12, NULL, NULL, N'2026-12-01'),
(N'henrik.lind@gmail.com', N'Freelancer', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), 13, NULL, NULL, N'2026-12-03'),
(N'clara.moreau@gmail.com', N'Freelancer', N'Google', NULL, 14, NULL, NULL, N'2026-12-03'),
(N'mateo.silva@gmail.com', N'Freelancer', N'Google', NULL, 15, NULL, NULL, N'2026-12-03'),
(N'lukas.novak@gmail.com', N'Freelancer', N'Google', NULL, 16, NULL, NULL, N'2026-12-04'),
(N'sofia.conti@gmail.com', N'Freelancer', N'Google', NULL, 17, NULL, NULL, N'2026-12-04'),
(N'eleni.pappas@gmail.com', N'Freelancer', N'Google', NULL, 18, NULL, NULL, N'2026-12-04'),
(N'bram.devries@gmail.com', N'Freelancer', N'Google', NULL, 19, NULL, NULL, N'2026-12-05'),
(N'maja.kowalska@gmail.com', N'Freelancer', N'Google', NULL, 20, NULL, NULL, N'2026-12-05'),
(N'kenji.sato@gmail.com', N'Freelancer', N'Google', NULL, 21, NULL, NULL, N'2026-12-05'),
(N'hana.takahashi@gmail.com', N'Freelancer', N'Google', NULL, 22, NULL, NULL, N'2026-12-05'),
(N'amara.diallo@dakarecom.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 1, NULL, N'2026-12-01'),
(N'tariro.moyo@hararagritech.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 2, NULL, N'2026-12-01'),
(N'youssef.benali@casamfg.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 3, NULL, N'2026-12-01'),
(N'camila.reyes@bogotahealth.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 4, NULL, N'2026-12-01'),
(N'diego.vargas@andesfinancial.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 5, NULL, N'2026-12-02'),
(N'valentina.cruz@manilamedia.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 6, NULL, N'2026-12-02'),
(N'andre.baptiste@baptisteretail.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 7, NULL, N'2026-12-02'),
(N'rafael.costa@portologistics.com', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 8, NULL, N'2026-12-02'),
(N'kasun.perera@lankatelecom.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 9, NULL, N'2026-12-02'),
(N'kavindi.silva@ceyloncc.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 10, NULL, N'2026-12-02'),
(N'sahan.jayawardena@serendibins.lk', N'Client', N'Google', NULL, NULL, 11, NULL, N'2026-12-03'),
(N'tharushi.fernando@galleecotours.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 12, NULL, N'2026-12-03'),
(N'dinuka.bandara@kandysmartagro.lk', N'Client', N'Google', NULL, NULL, 13, NULL, N'2026-12-03'),
(N'nethmi.w@lotusedtech.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 14, NULL, N'2026-12-04'),
(N'sandun.k@negombofish.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 15, NULL, N'2026-12-04'),
(N'hiruni.r@jaffnahealth.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 16, NULL, N'2026-12-04'),
(N'ravindu.d@mataralogistics.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 17, NULL, N'2026-12-05'),
(N'chamodi.g@kurutextiles.lk', N'Client', N'Email', HASHBYTES('SHA2_256', 'Demo@2026'), NULL, 18, NULL, N'2026-12-05');
GO

-- Row counts
SELECT 'AI_Category' AS TableName, COUNT(*) AS TotalRows FROM AI_Category UNION ALL
SELECT 'AI_Skill', COUNT(*) FROM AI_Skill UNION ALL
SELECT 'Freelancer', COUNT(*) FROM Freelancer UNION ALL
SELECT 'Client', COUNT(*) FROM Client UNION ALL
SELECT 'AdminStaff', COUNT(*) FROM AdminStaff UNION ALL
SELECT 'AI_Service', COUNT(*) FROM AI_Service UNION ALL
SELECT 'Freelancer_Skill', COUNT(*) FROM Freelancer_Skill UNION ALL
SELECT 'Freelancer_Service', COUNT(*) FROM Freelancer_Service UNION ALL
SELECT 'Project', COUNT(*) FROM Project UNION ALL
SELECT 'Project_Requirement', COUNT(*) FROM Project_Requirement UNION ALL
SELECT 'Proposal', COUNT(*) FROM Proposal UNION ALL
SELECT 'Assignment', COUNT(*) FROM Assignment UNION ALL
SELECT 'Payment', COUNT(*) FROM Payment UNION ALL
SELECT 'Review', COUNT(*) FROM Review UNION ALL
SELECT 'Complaint', COUNT(*) FROM Complaint UNION ALL
SELECT 'Portfolio', COUNT(*) FROM Portfolio UNION ALL
SELECT 'UserAccount', COUNT(*) FROM UserAccount;
GO
