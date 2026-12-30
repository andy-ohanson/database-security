# Azure SQL Security Auditing & Threat Investigation

I enabled database-level auditing in Azure SQL and traced three controlled events through Azure Monitor Log Analytics. The investigation confirmed **three event types**, **four classified columns** and **zero remaining temporary test principals**. The clinic dataset contained six synthetic records.

[Original SQL statements](lab8.sql) · [Kusto Query Language (KQL) queries](audit-queries.kql)

## Architecture and skills

```mermaid
flowchart LR
    Client["SQL client"] --> DB["Azure SQL Database"]
    DB -->|Database auditing| LA["Log Analytics workspace"]
    LA --> Table["AzureDiagnostics"]
    Table -->|SQLSecurityAuditEvents category| KQL["KQL investigation"]
```

I used the Azure portal to configure auditing, Visual Studio Code and T-SQL to verify database permissions, and KQL to correlate timestamps, action names and SQL statements. The investigation involved role-based access control, audit schema troubleshooting and sensitivity classification.

## Implementation and investigation

1. **Configure collection.** I created a Log Analytics workspace, enabled auditing on the database and saved the workspace as the destination. Server-level auditing was disabled.
2. **Generate controlled activity.** I recorded the UTC start time, attempted one intentional failed SQL sign-in and created a temporary role with `SELECT` on `clinic.PatientContact`. I added a test user without a login and verified membership.
3. **Check classified access.** I confirmed that `FullName`, `Email` and `Phone` were Confidential and `HealthCard` was Highly Confidential. A query selecting patient IDs, names and health cards returned six rows.
4. **Resolve the table mismatch.** The initial three-hour query against `SQLSecurityAuditEvents` returned no rows. I found the records in `AzureDiagnostics` by filtering on `Category == "SQLSecurityAuditEvents"`. I widened the window to 24 hours and mapped the actual fields, including `succeeded_s` and `statement_s`. The audit configuration stayed in place.

## Recorded outcomes

The original lab ran on **8 December 2026**. Times below are UTC.

| Event | Time | Investigation finding |
| --- | --- | --- |
| Failed authentication | 22:58:18 | The failure filter also returned unsuccessful SQL batches. I used the action name `DATABASE AUTHENTICATION FAILED` to identify the rejected login. |
| Permission change | 23:10:37 | The successful batch showed role creation, a read grant and user creation. The final `ALTER ROLE` text was partly outside the capture. A separate membership query at 23:23:17 confirmed the assignment. |
| Classified access | 23:31:16 | A record with nonempty sensitivity metadata contained the expected `SELECT`. The expanded view showed only part of the XML. The classification catalog independently confirmed the four labels. |

I removed the membership, user and role. The final count in `sys.database_principals` was **0** for the two temporary names. The database and workspace were retained.

## Evidence and scope

The original CPAN 363 report and screenshots document the investigation. The SQL copy omits only two student header comments. The KQL is unchanged and uses the original 24-hour window.

The selected screenshots follow the original figure numbers. Opaque masks cover identifiers and connection details. All patient data is synthetic.

<details>
<summary>Workspace and database auditing</summary>

![Figure 2. The Log Analytics workspace was active in Canada Central.](screenshots/02-workspace.png)

*Figure 2. The Log Analytics workspace was active in Canada Central.*

![Figure 4. Azure confirmed the database auditing settings. Server-level auditing was disabled.](screenshots/04-auditing-saved.png)

*Figure 4. Azure confirmed the database auditing settings. Server-level auditing was disabled.*

![Figure 5. The saved configuration shows Log Analytics as the destination.](screenshots/05-audit-destination.png)

*Figure 5. The saved configuration shows Log Analytics as the destination.*

</details>

<details>
<summary>Controlled activity</summary>

![Figure 6. I recorded the start time at 22:43:20 UTC.](screenshots/06-start-time.png)

*Figure 6. I recorded the start time at 22:43:20 UTC.*

![Figure 7. The SQL client rejected the intentional sign-in attempt.](screenshots/07-failed-login.png)

*Figure 7. The SQL client rejected the intentional sign-in attempt.*

![Figure 9. The membership query returned one row for the temporary user and role.](screenshots/09-role-membership.png)

*Figure 9. The membership query returned one row for the temporary user and role.*

![Figure 10. The catalog listed three Confidential columns and one Highly Confidential column.](screenshots/10-classification.png)

*Figure 10. The catalog listed three Confidential columns and one Highly Confidential column.*

![Figure 11. The classified query returned six synthetic patient records.](screenshots/11-synthetic-patient-access.png)

*Figure 11. The classified query returned six synthetic patient records.*

</details>

<details>
<summary>Audit table troubleshooting</summary>

![Figure 14. The three-hour query against the dedicated table returned no rows.](screenshots/14-initial-no-results.png)

*Figure 14. The three-hour query against the dedicated table returned no rows.*

![Figure 15. Filtering AzureDiagnostics by category returned audit records.](screenshots/15-table-discovery.png)

*Figure 15. Filtering AzureDiagnostics by category returned audit records.*

![Figure 16. The revised projection exposed the timestamps, status and SQL text.](screenshots/16-diagnostic-schema.png)

*Figure 16. The revised projection exposed the timestamps, status and SQL text.*

</details>

<details>
<summary>Event investigation</summary>

![Figure 17. The action name separated the failed login from unsuccessful SQL batches.](screenshots/17-authentication-failure.png)

*Figure 17. The action name separated the failed login from unsuccessful SQL batches.*

![Figure 18. The sensitivity filter returned one event at 23:31:16 UTC.](screenshots/18-sensitivity-query.png)

*Figure 18. The sensitivity filter returned one event at 23:31:16 UTC.*

![Figure 19. The role and user filter matched the permission batch and the membership check.](screenshots/19-permission-query.png)

*Figure 19. The role and user filter matched the permission batch and the membership check.*

![Figure 21. The expanded record shows the SELECT statement and partial sensitivity metadata.](screenshots/21-classified-select.png)

*Figure 21. The expanded record shows the SELECT statement and partial sensitivity metadata.*

![Figure 22. The successful batch included role creation, a SELECT grant and user creation.](screenshots/22-permission-batch.png)

*Figure 22. The successful batch included role creation, a SELECT grant and user creation.*

</details>

<details>
<summary>Cleanup</summary>

![Figure 23. The final count for the two temporary principals was zero.](screenshots/23-cleanup-zero.png)

*Figure 23. The final count for the two temporary principals was zero.*

</details>

## Recommended controls

- **Least privilege.** Separate audit administration from database administration. Limit policy changes and log access to designated roles.
- **Log protection and retention.** Restrict access to SQL text, identities and client addresses. Set retention according to investigation and compliance needs. Consider immutable archival for records requiring tamper resistance.
- **Monitoring.** Alert on audit policy changes, repeated authentication failures and unexpected grants. Review sensitive reads against approved access patterns.

This was a manual investigation of controlled lab activity. These recommendations describe future controls.
