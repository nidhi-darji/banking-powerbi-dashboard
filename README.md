# Banking and Financial Data Analysis Dashboard

A Power BI dashboard that looks at bank transactions, deposits, withdrawals and loans to find trends and unusual activity.

![Banking Dashboard](Banking_Dashboard.png)

## Business questions

- How do deposits and withdrawals change each month?
- Which channels do customers use most?
- Which types of loans are most likely to go bad?
- Which transactions look unusual and need a review?

## Tools

- **Python:** data preparation and anomaly detection
- **SQL:** analysis queries
- **Excel:** summary report
- **Power BI:** data model, DAX measures and dashboard

## Data

The data is **simulated**. Real bank data is private, so this project uses generated data for 2024 and 2025.

| Table | Rows |
| --- | --- |
| Customers | 5,000 |
| Transactions | about 200,000 |
| Loans | 2,000 |
| EMI payments | about 40,000 |

## Key findings

- Business loans go bad most often: about 9%, compared with 1-3% for other loan types.
- 3.6% of the total loan amount is in bad loans (NPA).
- About 97% of EMIs were collected.
- 1,110 transactions were flagged for review, and 46 of them were high risk.

## Recommendations

- Check business loan applications more strictly.
- Review the 46 high-risk transactions first.
- Send reminders before the EMI due date to customers who often pay late.

## Files

- `Banking_Dashboard.pbix`: Power BI file (open it with Power BI Desktop)
- `Banking_Dashboard.pdf`: PDF copy of the dashboard
- `Banking_Dashboard.png`: picture of the dashboard
- `Banking_Analysis_Report.xlsx`: Excel report with summary tables and charts
- `02_analysis_queries.sql`: SQL queries used for the analysis

## Author

**Nidhi Darji**, M.Sc. Big Data Analytics student, Ahmedabad
