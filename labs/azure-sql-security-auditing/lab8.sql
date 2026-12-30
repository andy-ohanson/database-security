-- =====================================================
-- CPAN 363 - Database Security
-- Lab 08: Turning On Auditing
-- =====================================================

-- Part 3.1: Record the test start time

SELECT
    DB_NAME() AS CurrentDatabase,
    USER_NAME() AS DatabaseUser,
    SYSDATETIMEOFFSET() AS TestStartTime,
    SYSUTCDATETIME() AS TestStartTimeUTC;

-- =====================================================
-- Part 3.3: Generate permission change events
-- =====================================================

CREATE ROLE audit_test_role;

GRANT SELECT ON clinic.PatientContact
TO audit_test_role;

CREATE USER audit_test_user WITHOUT LOGIN;

ALTER ROLE audit_test_role
ADD MEMBER audit_test_user;


-- Verify test role membership

SELECT
    r.name AS RoleName,
    m.name AS MemberName
FROM sys.database_role_members AS drm
INNER JOIN sys.database_principals AS r
    ON drm.role_principal_id = r.principal_id
INNER JOIN sys.database_principals AS m
    ON drm.member_principal_id = m.principal_id
WHERE r.name = 'audit_test_role';

-- =====================================================
-- Part 3.4: Verify existing data classifications
-- =====================================================

SELECT
    OBJECT_SCHEMA_NAME(sc.major_id) AS SchemaName,
    OBJECT_NAME(sc.major_id) AS TableName,
    c.name AS ColumnName,
    sc.label AS SensitivityLabel,
    sc.information_type AS InformationType
FROM sys.sensitivity_classifications AS sc
INNER JOIN sys.columns AS c
    ON sc.major_id = c.object_id
    AND sc.minor_id = c.column_id
WHERE sc.major_id =
    OBJECT_ID('clinic.PatientContact');


    -- Generate classified data access event

SELECT PatientID, FullName, HealthCard
FROM clinic.PatientContact;

-- =====================================================
-- Part 5.4: Clean up temporary audit test objects
-- =====================================================

ALTER ROLE audit_test_role
DROP MEMBER audit_test_user;

DROP USER audit_test_user;

DROP ROLE audit_test_role;

-- Verify that temporary security objects were removed

SELECT
    name,
    type_desc
FROM sys.database_principals
WHERE name IN (
    'audit_test_role',
    'audit_test_user'
);

-- Final cleanup confirmation
SELECT COUNT(*) AS RemainingTestPrincipals
FROM sys.database_principals
WHERE name IN ('audit_test_role', 'audit_test_user');
