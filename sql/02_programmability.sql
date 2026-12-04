--------FUNCTIONS--------------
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

-- Calculates Freelancer Profficiency Level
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

-- Average rating of a freelancer based on client review
CREATE OR ALTER FUNCTION dbo.fn_FreelancerAvgRating (@FreelancerID INT)
RETURNS DECIMAL(3,2)
AS
BEGIN
    RETURN (
        SELECT AVG(CAST(r.Rating AS DECIMAL(5,2)))
        FROM Review r
        JOIN Assignment a ON a.AssignmentID = r.AssignmentID
        WHERE a.FreelancerID = @FreelancerID 
          AND r.ReviewerRole = 'Client'
    );
END;
GO

-- Commission Fee
CREATE OR ALTER FUNCTION dbo.fn_PlatformFee (@Amount DECIMAL(10,2))
RETURNS DECIMAL(10,2)
AS
BEGIN
    IF @Amount IS NULL OR @Amount <= 0 RETURN 0;
    IF @Amount * 0.10 < 5 RETURN 5;
    RETURN ROUND(@Amount * 0.10, 2);
END;
GO

-- Sum of all the completed payments of a client
CREATE OR ALTER FUNCTION dbo.fn_ClientTotalSpend (@ClientID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    RETURN ISNULL((
        SELECT SUM(pay.Amount)
        FROM Payment pay
        JOIN Assignment a ON a.AssignmentID = pay.AssignmentID
        JOIN Project p    ON p.ProjectID    = a.ProjectID
        WHERE p.ClientID = @ClientID 
          AND pay.Status = 'Paid'
    ), 0);
END;
GO

-- Deadline Countdown
CREATE OR ALTER FUNCTION dbo.fn_ProjectDaysRemaining (@ProjectID INT)
RETURNS INT
AS
BEGIN
    RETURN (SELECT DATEDIFF(DAY, GETDATE(), Deadline) FROM Project WHERE ProjectID = @ProjectID);
END;
GO

-------------------TRIGGERS-------------------
--Block proposals submitted for closed projects or before the deadline
CREATE OR ALTER TRIGGER trg_Proposal_Validate
ON Proposal AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 
        FROM inserted i
        JOIN Project p ON p.ProjectID = i.ProjectID
        WHERE p.Status <> 'Open' OR i.SubmittedDate < p.PostedDate
    )
        THROW 50001, 'Proposals can only be sent to Open projects.', 1;
END;
GO

--Automating Workflow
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
    FROM Proposal pr 
    JOIN inserted i ON i.ProjectID = pr.ProjectID
    WHERE pr.ProposalID <> i.ProposalID AND pr.Status = 'Submitted';

    UPDATE Freelancer SET Availability = 'Busy'
    WHERE FreelancerID IN (SELECT FreelancerID FROM inserted WHERE Status = 'Active');
END;
GO

--Sync Project Status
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
    FROM Assignment a 
    JOIN inserted i ON i.AssignmentID = a.AssignmentID
    WHERE i.Status IN ('Completed', 'Cancelled') AND a.EndDate IS NULL;

    UPDATE Freelancer SET Availability = 'Available'
    WHERE Availability = 'Busy'
      AND FreelancerID IN (SELECT FreelancerID FROM inserted WHERE Status IN ('Completed', 'Cancelled'))
      AND FreelancerID NOT IN (SELECT FreelancerID FROM Assignment WHERE Status = 'Active');
END;
GO

-- Recalculation in case of a payment change
CREATE OR ALTER TRIGGER trg_Payment_UpdateAssignment
ON Payment AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE a
    SET AmountPaid = ISNULL((
        SELECT SUM(Amount) 
        FROM Payment p
        WHERE p.AssignmentID = a.AssignmentID AND p.Status = 'Paid'
    ), 0)
    FROM Assignment a
    WHERE a.AssignmentID IN (
        SELECT AssignmentID FROM inserted
        UNION 
        SELECT AssignmentID FROM deleted
    );
END;
GO

-- Validating a review
CREATE OR ALTER TRIGGER trg_Review_UpdateFreelancerRating
ON Review AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 
        FROM inserted i
        JOIN Assignment a ON a.AssignmentID = i.AssignmentID
        WHERE a.Status <> 'Completed' OR i.ReviewDate < a.EndDate
    )
        THROW 50002, 'Reviews are only allowed after the work is completed.', 1;

    UPDATE Freelancer
    SET AvgRating = dbo.fn_FreelancerAvgRating(FreelancerID)
    WHERE FreelancerID IN (
        SELECT a.FreelancerID 
        FROM Assignment a
        WHERE a.AssignmentID IN (
            SELECT AssignmentID FROM inserted
            UNION 
            SELECT AssignmentID FROM deleted
        )
    );
END;
GO

------------------VIEWS-----------------------------------
--performance and earning matrix
CREATE OR ALTER VIEW vw_FreelancerProjectSummary
AS
SELECT f.FreelancerID,
       f.FirstName + ' ' + f.LastName AS FreelancerName,
       f.Country, f.HourlyRate, f.Availability, f.AvgRating,
       (SELECT COUNT(*) FROM Proposal p   WHERE p.FreelancerID = f.FreelancerID)                             AS ProposalsSent,
       (SELECT COUNT(*) FROM Proposal p   WHERE p.FreelancerID = f.FreelancerID AND p.Status = 'Accepted')   AS ProposalsAccepted,
       (SELECT COUNT(*) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID AND a.Status = 'Active')      AS ActiveProjects,
       (SELECT COUNT(*) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID AND a.Status = 'Completed')   AS CompletedProjects,
       (SELECT ISNULL(SUM(a.AmountPaid), 0) FROM Assignment a WHERE a.FreelancerID = f.FreelancerID)          AS TotalEarned,
       (SELECT COUNT(*) FROM Portfolio po WHERE po.FreelancerID = f.FreelancerID AND po.Status = 'Published') AS PublishedPortfolioItems
FROM Freelancer f;
GO

--For client (project pipeline and overview)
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

-- Financial Breakdown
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

-- Marketting prices and Supply Matrix
CREATE OR ALTER VIEW vw_AIServiceReport
AS
SELECT s.ServiceID, s.ServiceName, cat.CategoryName, s.BasePrice, s.StandardDeliveryDays,
       COUNT(fs.FreelancerID)                               AS FreelancersOffering,
       SUM(CASE WHEN fs.IsAvailable = 1 THEN 1 ELSE 0 END)  AS CurrentlyAvailable,
       MIN(fs.CustomRate)                                   AS LowestRate,
       MAX(fs.CustomRate)                                   AS HighestRate,
       CAST(AVG(fs.CustomRate) AS DECIMAL(10,2))            AS AverageRate
FROM AI_Service s
JOIN AI_Category cat            ON cat.CategoryID = s.CategoryID
LEFT JOIN Freelancer_Service fs ON fs.ServiceID   = s.ServiceID
GROUP BY s.ServiceID, s.ServiceName, cat.CategoryName, s.BasePrice, s.StandardDeliveryDays;
GO

-- Public facing directory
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

------------PROCEDURES-------------------
--Creating a new project parses SkillIDs into Project_Requirement rows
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

--Accepts valid proposals and create corresponding assignments
CREATE OR ALTER PROCEDURE sp_AcceptProposal
    @ProposalID INT, @NewAssignmentID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1 
        FROM Proposal pr 
        JOIN Project p ON p.ProjectID = pr.ProjectID
        WHERE pr.ProposalID = @ProposalID AND pr.Status = 'Submitted' AND p.Status = 'Open'
    )
        THROW 50020, 'This proposal cannot be accepted (not Submitted, or project not Open).', 1;

    INSERT INTO Assignment (ProjectID, FreelancerID, ProposalID, AgreedAmount)
    SELECT ProjectID, FreelancerID, ProposalID, BidAmount
    FROM Proposal WHERE ProposalID = @ProposalID;

    SET @NewAssignmentID = SCOPE_IDENTITY();
END;
GO

-- Log payment and auto complete final payoff
CREATE OR ALTER PROCEDURE sp_RecordPayment
    @AssignmentID INT, @Amount DECIMAL(10,2),
    @PaymentType NVARCHAR(20) = 'Milestone', @PaymentMethod NVARCHAR(30) = 'Bank Transfer',
    @Status NVARCHAR(20) = 'Paid'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Outstanding DECIMAL(10,2) = (
        SELECT OutstandingAmount FROM Assignment WHERE AssignmentID = @AssignmentID AND Status = 'Active'
    );

    IF @Outstanding IS NULL
        THROW 50030, 'Assignment not found or not Active.', 1;
    IF @Status = 'Paid' AND @Amount > @Outstanding
        THROW 50031, 'Payment is larger than the amount still owed.', 1;

    BEGIN TRANSACTION;
        INSERT INTO Payment (AssignmentID, Amount, PaymentType, PaymentMethod, Status, PaymentDate)
        VALUES (
            @AssignmentID, @Amount, @PaymentType, @PaymentMethod, @Status,
            IIF(@Status = 'Paid', CAST(GETDATE() AS DATE), NULL)
        );

        IF @PaymentType = 'Final'
           AND (SELECT OutstandingAmount FROM Assignment WHERE AssignmentID = @AssignmentID) = 0
            UPDATE Assignment SET Status = 'Completed' WHERE AssignmentID = @AssignmentID;
    COMMIT;

    SELECT * FROM vw_ProjectPaymentSummary WHERE AssignmentID = @AssignmentID;
END;
GO

--Filter searching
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

-- Register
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
        VALUES (
            @Email, 'Freelancer', @AuthProvider,
            IIF(@Password IS NULL, NULL, HASHBYTES('SHA2_256', @Password)), @NewFreelancerID
        );
    COMMIT;
END;
GO

-- New Portfolio additions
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

-- Dashboard reports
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

-- Generate monthly revenue report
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
