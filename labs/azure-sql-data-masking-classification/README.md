# Azure SQL Dynamic Data Masking and Classification

I used six **synthetic patient records** in `clinic.PatientContact` to test how much information reception and nursing staff could see. Reception needed phone numbers to identify callers. Nursing needed the original values across the table. All names, contact details, health-card numbers and scores in this lab are fictional.

## Recorded results

| Context | Phone | Name, email and health card | Risk score |
| --- | --- | --- | --- |
| Administrator | Full | Full | Not selected in the baseline |
| Reception before `UNMASK` | Masked | Masked | Randomized on each read |
| Reception after column-level `UNMASK` | Full | Masked | Still masked |
| Nursing after table-level `UNMASK` | Full | Full | Original values |

The administrator and reception returned the same first three patient IDs. For patient 1, reception saw `XXX-XXX-0101` before the grant and `416-555-0101` afterward. The other contact fields stayed masked.

## Implementation

The [original portfolio SQL](sql/data-masking-and-classification.sql) creates the table, loads the six records and uses `EXECUTE AS USER` and `REVERT` to compare roles. Both roles received table-level `SELECT`. I granted `UNMASK` on `Phone` alone to `reception_role` and on the entire table to `nursing_role`.

| Mask function | Columns | Display behavior |
| --- | --- | --- |
| `partial()` | `FullName`, `Phone` | Keeps the first and last name characters or the last four phone digits. |
| `email()` | `Email` | Reveals the first character and substitutes a masked address. |
| `default()` | `HealthCard` | Displays `xxxx`. |
| `random(1,10)` | `RiskScore` | Displays a random integer from 1 through 10. |

I added and then removed a default mask on `City`. The recorded inventory showed five masked columns using four functions. The query lists all visible masked columns in the database.

## Evidence

These are original, unchanged screenshots from the course report. Figures 1 and 2 are held for privacy review. The remaining figures retain their original numbering.

### Random mask across two reads

Reception saw scores of 6, 10 and 7 on the first read and 10, 1 and 6 on the second for patients 1–3.

![Figure 3. Two reception reads of masked scores](screenshots/03_random_mask.png)

### Granular permissions

Reception saw full phone numbers while names, email addresses and health cards remained masked.

![Figure 4. Reception after the phone grant](screenshots/04_reception_phone.png)

Nursing saw all five original values, including scores of 7, 3 and 9.

![Figure 5. Nursing after the table grant on synthetic data](screenshots/05_nursing_table.png)

The catalog reported `OBJECT_OR_COLUMN` for both roles. The grant statements identify the exact scope.

![Figure 6. Explicit UNMASK permissions](screenshots/06_unmask_grants.png)

### Inference through query predicates

Reception saw a displayed score of 6 for patient 3.

![Figure 7. Masked score for patient 3](screenshots/07_masked_score.png)

The course report records three counts for patient 3. The predicates `RiskScore > 5`, `RiskScore > 8` and `RiskScore = 9` each returned one match. The equality check confirmed the stored score of 9, consistent with the nursing result. Part 4.2 of the SQL records all three count queries under `reception_user`.

![Figure 8. Three matching counts](screenshots/08_predicate_counts.png)

### Sensitivity classification

The SQL inventory showed four classified columns, each with `is_masked = 1`. I labeled `HealthCard` **Highly Confidential** (National ID) and `FullName`, `Email` and `Phone` **Confidential** (Name or Contact Info).

![Figure 9. Classification labels and mask status](screenshots/09_classification_sql.png)

The Azure portal showed the same four classifications. Its five recommendations were separate from the applied labels.

![Figure 10. Applied classifications in the Azure portal](screenshots/10_classification_portal.png)

## Limits and further work

Masking changes displayed results. Predicates still evaluate stored values, so a user with direct table access can infer a hidden score. I would give reception a restricted view that omits `RiskScore` and remove direct table access. Sensitivity labels help reviewers prioritize audit events when auditing is enabled. Labels alone do not restrict access.

The findings come from the original CPAN 363 lab. The SQL creates objects and grants permissions in a dedicated lab database. It was reviewed without rerunning it.
