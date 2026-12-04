--------CLAUDE WAS USED SINCE FAILURES WERE MET---------
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE FreelanceDB;
GO

/* ---------- Views ---------- */
SELECT * FROM dbo.vw_FreelancerProjectSummary ORDER BY TotalEarned DESC;   -- Sandes
SELECT * FROM dbo.vw_ClientProjectSummary     ORDER BY TotalBudget DESC;   -- Minon
SELECT * FROM dbo.vw_ProjectPaymentSummary    ORDER BY OutstandingAmount DESC; -- Nethuli
SELECT * FROM dbo.vw_AIServiceReport          ORDER BY FreelancersOffering DESC; -- Sonali
SELECT * FROM dbo.vw_FreelancerPublicProfile  WHERE Country = 'Japan';     -- Sandes
GO

/* ---------- Functions ---------- */
SELECT dbo.fn_ProficiencyRank('Advanced')       AS AdvancedRank,          -- Tashma
       dbo.fn_FreelancerSkillMatch(17, 16)      AS SofiaMatchForProject16,-- Tashma
       dbo.fn_FreelancerAvgRating(1)            AS MinhoRating,           -- Sandes
       dbo.fn_PlatformFee(1700.00)              AS FeeOn1700,             -- Sonali
       dbo.fn_ClientTotalSpend(5)               AS DiegoTotalPaid,        -- Sashen
       dbo.fn_ProjectDaysRemaining(14)          AS DaysLeftProject14;     -- Minon

-- rank every proposal on project 14 by skill match
SELECT pr.ProposalID, f.FirstName + ' ' + f.LastName AS Freelancer, pr.BidAmount,
       dbo.fn_FreelancerSkillMatch(pr.FreelancerID, pr.ProjectID) AS MatchPercent
FROM dbo.Proposal pr JOIN dbo.Freelancer f ON f.FreelancerID = pr.FreelancerID
WHERE pr.ProjectID = 14
ORDER BY MatchPercent DESC, pr.BidAmount;
GO

/* ---------- Stored procedures (read only) ---------- */
EXEC dbo.sp_FindFreelancersBySkill @SkillName = N'RAG', @MinLevel = N'Advanced';          -- Tashma
EXEC dbo.sp_FindFreelancersBySkill @SkillName = N'Forecast', @MaxHourlyRate = 50, @OnlyAvailable = 1;
EXEC dbo.sp_FreelancerReport @FreelancerID = 13;                                          -- Sandes
EXEC dbo.sp_RevenueReport @FromDate = '2026-12-01', @ToDate = '2027-01-31';               -- Sonali
GO

/* ---------- Trigger + SP demo 1 : post a project, accept a proposal ---------- */
BEGIN TRANSACTION;
    DECLARE @NewProject INT, @NewAssignment INT;

    EXEC dbo.sp_RegisterProject                                                  -- Minon
         @ClientID = 12, @CategoryID = 3,
         @Title = N'Tourist Review Sentiment Tracker',
         @Description = N'Classify TripAdvisor-style reviews of Galle eco tours.',
         @Budget = 1200.00, @Deadline = '2027-03-31',
         @SkillIDs = N'5', @NewProjectID = @NewProject OUTPUT;
    SELECT * FROM dbo.Project WHERE ProjectID = @NewProject;
    SELECT * FROM dbo.Project_Requirement WHERE ProjectID = @NewProject;

    -- accept Linh's proposal on project 1 -> trg_Assignment_AfterInsert       -- Nethuli
    SELECT ProjectID, Status FROM dbo.Project WHERE ProjectID = 1;              -- Open
    EXEC dbo.sp_AcceptProposal @ProposalID = 1, @NewAssignmentID = @NewAssignment OUTPUT;
    SELECT ProjectID, Status FROM dbo.Project WHERE ProjectID = 1;              -- In Progress
    SELECT ProposalID, FreelancerID, Status FROM dbo.Proposal WHERE ProjectID = 1; -- 1 Accepted, 2+3 Rejected
    SELECT FreelancerID, Availability FROM dbo.Freelancer WHERE FreelancerID = 3; -- Busy
ROLLBACK TRANSACTION;
GO

/* ---------- Trigger + SP demo 2 : payment updates the outstanding amount ---------- */
BEGIN TRANSACTION;
    SELECT AssignmentID, AgreedAmount, AmountPaid, OutstandingAmount, Status
    FROM dbo.Assignment WHERE AssignmentID = 1;                                 -- 1700 outstanding

    EXEC dbo.sp_RecordPayment @AssignmentID = 1, @Amount = 1700.00,            -- Sashen
         @PaymentType = N'Final', @PaymentMethod = N'Bank Transfer';

    SELECT AssignmentID, AmountPaid, OutstandingAmount, Status
    FROM dbo.Assignment WHERE AssignmentID = 1;                                 -- 0 outstanding, Completed
    SELECT ProjectID, Status FROM dbo.Project WHERE ProjectID = 2;              -- Completed (trg_Assignment_StatusSync)

    -- now a review is allowed -> AvgRating of Tariq is set automatically
    INSERT INTO dbo.Review (AssignmentID, ReviewerRole, Rating, Comments, ReviewDate)
    VALUES (1, 'Client', 4, N'Solid defect detector, a little late.', '2027-02-20');
    SELECT FreelancerID, FirstName, AvgRating FROM dbo.Freelancer WHERE FreelancerID = 6;
ROLLBACK TRANSACTION;
GO

/* ---------- Integrity demo : these are all rejected ---------- */
BEGIN TRY   -- over-payment (stopped by sp_RecordPayment and the CHECK on Assignment)
    EXEC dbo.sp_RecordPayment @AssignmentID = 3, @Amount = 5000.00;
END TRY
BEGIN CATCH SELECT 'Over-payment blocked' AS Test, ERROR_MESSAGE() AS Message; END CATCH;
GO
BEGIN TRY   -- review on an active assignment (trigger)
    INSERT INTO dbo.Review (AssignmentID, ReviewerRole, Rating) VALUES (3, 'Client', 5);
END TRY
BEGIN CATCH SELECT 'Review on active work blocked' AS Test, ERROR_MESSAGE() AS Message; END CATCH;
GO
BEGIN TRY   -- proposal on a completed project (trigger)
    INSERT INTO dbo.Proposal (ProjectID, FreelancerID, BidAmount, DeliveryDays) VALUES (4, 14, 900, 10);
END TRY
BEGIN CATCH SELECT 'Proposal on closed project blocked' AS Test, ERROR_MESSAGE() AS Message; END CATCH;
GO
BEGIN TRY   -- complaint raised by both a client and a freelancer (CHECK)
    INSERT INTO dbo.Complaint (ProjectID, ClientID, FreelancerID, Subject, Details) VALUES (2, 3, 6, N'x', N'y');
END TRY
BEGIN CATCH SELECT 'Complaint raiser rule' AS Test, ERROR_MESSAGE() AS Message; END CATCH;
GO

/* ---------- Login check used by the website (email + password) ---------- */
SELECT ua.AccountID, ua.AccountRole, a.FullName
FROM dbo.UserAccount ua JOIN dbo.AdminStaff a ON a.AdminID = ua.AdminID
WHERE ua.Email = 'nethuli.fernando@neuralgig.com'
  AND ua.PasswordHash = HASHBYTES('SHA2_256', 'Admin@2026');
GO

/* ---------- Manager reports ---------- */
-- projects per category and status
SELECT c.CategoryName, p.Status, COUNT(*) AS Projects, SUM(p.Budget) AS TotalBudget
FROM dbo.Project p JOIN dbo.AI_Category c ON c.CategoryID = p.CategoryID
GROUP BY c.CategoryName, p.Status ORDER BY c.CategoryName, p.Status;

-- most in-demand skills (requirements vs. freelancers who have them)
SELECT s.SkillName,
       (SELECT COUNT(*) FROM dbo.Project_Requirement r WHERE r.SkillID = s.SkillID) AS TimesRequired,
       (SELECT COUNT(*) FROM dbo.Freelancer_Skill fs  WHERE fs.SkillID = s.SkillID) AS FreelancersWithSkill
FROM dbo.AI_Skill s ORDER BY TimesRequired DESC;

-- complaints handled per admin
SELECT a.FullName, COUNT(c.ComplaintID) AS Complaints,
       SUM(CASE WHEN c.Status IN ('Resolved','Dismissed') THEN 1 ELSE 0 END) AS Closed
FROM dbo.AdminStaff a LEFT JOIN dbo.Complaint c ON c.HandledByAdminID = a.AdminID
GROUP BY a.FullName ORDER BY Complaints DESC;
GO
