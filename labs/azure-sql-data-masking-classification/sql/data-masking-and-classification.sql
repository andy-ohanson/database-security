-- Part 1. Create the lab table and seed synthetic data.
SELECT DB_NAME() AS database_name, USER_NAME() AS database_user;
GO

IF SCHEMA_ID(N'clinic') IS NULL
    EXEC(N'CREATE SCHEMA clinic AUTHORIZATION dbo;');
GO

CREATE TABLE clinic.PatientContact
(
    PatientID INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(100) MASKED WITH (FUNCTION = 'partial(1,"xxxxx",1)'),
    Email NVARCHAR(150) MASKED WITH (FUNCTION = 'email()'),
    Phone VARCHAR(20) MASKED WITH (FUNCTION = 'partial(0,"XXX-XXX-",4)'),
    HealthCard CHAR(12) MASKED WITH (FUNCTION = 'default()'),
    RiskScore INT MASKED WITH (FUNCTION = 'random(1,10)'),
    City NVARCHAR(60)
);

INSERT INTO clinic.PatientContact
    (FullName, Email, Phone, HealthCard, RiskScore, City)
VALUES
    (N'Amara Okafor', N'a.okafor@example.invalid', '416-555-0101', '100000000001', 7, N'Toronto'),
    (N'Bao Nguyen',   N'b.nguyen@example.invalid', '416-555-0102', '100000000002', 3, N'Etobicoke'),
    (N'Carla Silva',  N'c.silva@example.invalid',  '416-555-0103', '100000000003', 9, N'Toronto'),
    (N'Devi Rao',     N'd.rao@example.invalid',    '416-555-0104', '100000000004', 2, N'Mississauga'),
    (N'Elias Haddad', N'e.haddad@example.invalid', '416-555-0105', '100000000005', 5, N'Toronto'),
    (N'Fiona Petrov', N'f.petrov@example.invalid', '416-555-0106', '100000000006', 8, N'Brampton');
GO

ALTER TABLE clinic.PatientContact
    ALTER COLUMN City ADD MASKED WITH (FUNCTION = 'default()');

ALTER TABLE clinic.PatientContact
    ALTER COLUMN City DROP MASKED;

SELECT OBJECT_NAME(object_id) AS table_name,
       name AS column_name,
       masking_function
FROM sys.masked_columns
WHERE is_masked = 1;


-- Part 2. Create the roles and test users.
CREATE ROLE reception_role;
CREATE ROLE nursing_role;

CREATE USER reception_user WITHOUT LOGIN;
CREATE USER nurse_user WITHOUT LOGIN;

ALTER ROLE reception_role ADD MEMBER reception_user;
ALTER ROLE nursing_role ADD MEMBER nurse_user;

GRANT SELECT ON clinic.PatientContact TO reception_role, nursing_role;
GO

-- Administrator baseline.
SELECT N'Administrator' AS test_context,
       PatientID, FullName, Email, Phone, HealthCard
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

-- Reception baseline before the phone UNMASK grant.
EXECUTE AS USER = 'reception_user';

SELECT USER_NAME() AS test_context,
       PatientID, FullName, Email, Phone, HealthCard
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

REVERT;

-- Part 2.3. Compare the random mask across two reads.
EXECUTE AS USER = 'reception_user';

SELECT 1 AS run_number, PatientID, RiskScore
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

SELECT 2 AS run_number, PatientID, RiskScore
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

REVERT;

-- Part 3.1. Allow reception to see full phone numbers.
GRANT UNMASK ON clinic.PatientContact (Phone) TO reception_role;

EXECUTE AS USER = 'reception_user';

SELECT USER_NAME() AS test_context,
       PatientID, FullName, Email, Phone, HealthCard
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

REVERT;

-- Part 3.2. Allow nursing to see the original values across the table.
GRANT UNMASK ON clinic.PatientContact TO nursing_role;

EXECUTE AS USER = 'nurse_user';

SELECT USER_NAME() AS test_context,
       PatientID, FullName, Email, Phone, HealthCard, RiskScore
FROM clinic.PatientContact
WHERE PatientID <= 3
ORDER BY PatientID;

REVERT;

-- Part 3.3. List explicit UNMASK grants for PatientContact.
SELECT pr.name AS who, pe.permission_name, pe.class_desc AS level 
FROM   sys.database_permissions AS pe 
JOIN   sys.database_principals  AS pr 
       ON pr.principal_id = pe.grantee_principal_id 
WHERE  pe.permission_name = 'UNMASK'; 

-- Part 4.1. Check RiskScore from the reception user's perspective.
EXECUTE AS USER = 'reception_user';

SELECT USER_NAME() AS test_context,
       PatientID,
       RiskScore
FROM clinic.PatientContact
WHERE PatientID = 3;

REVERT;

-- Part 4.2. Count the number of RiskScore values above 5, above 8, and equal to 9 for PatientID = 3.
EXECUTE AS USER = 'reception_user'; 
    SELECT COUNT(*) AS above_5 FROM clinic.PatientContact     WHERE PatientID = 3 AND RiskScore > 5; 
  
    SELECT COUNT(*) AS above_8 FROM clinic.PatientContact     WHERE PatientID = 3 AND RiskScore > 8; 
  
    SELECT COUNT(*) AS is_9 FROM clinic.PatientContact 
    WHERE PatientID = 3 AND RiskScore = 9; REVERT; 

-- Part 5.1. Classify four sensitive columns.
ADD SENSITIVITY CLASSIFICATION TO clinic.PatientContact.HealthCard
    WITH (LABEL = 'Highly Confidential', INFORMATION_TYPE = 'National ID');

ADD SENSITIVITY CLASSIFICATION TO
    clinic.PatientContact.Email, clinic.PatientContact.Phone
    WITH (LABEL = 'Confidential', INFORMATION_TYPE = 'Contact Info');

ADD SENSITIVITY CLASSIFICATION TO clinic.PatientContact.FullName
    WITH (LABEL = 'Confidential', INFORMATION_TYPE = 'Name');

-- Part 5.2. Report classification labels alongside mask status.
SELECT OBJECT_NAME(sc.major_id) AS table_name, 
       c.name                   AS column_name,        sc.label, 
       sc.information_type, 
       ISNULL(mc.is_masked, 0)  AS is_masked 
FROM   sys.sensitivity_classifications AS sc 
JOIN   sys.columns AS c 
       ON c.object_id = sc.major_id AND c.column_id = sc.minor_id 
LEFT   JOIN sys.masked_columns AS mc 
       ON mc.object_id = c.object_id AND mc.column_id = c.column_id ORDER  BY sc.label DESC; 
