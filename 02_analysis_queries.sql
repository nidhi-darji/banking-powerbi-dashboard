-- =====================================================================
-- Banking & Financial Data Analysis - SQL queries, grouped by module
-- Dialect: SQLite. MySQL swaps:
--   strftime('%Y-%m', col)              ->  DATE_FORMAT(col, '%Y-%m')
--   CAST(strftime('%H', col) AS INT)    ->  HOUR(col)
--   julianday(a) - julianday(b)         ->  DATEDIFF(a, b)
--   datetime(col, '-60 minutes')        ->  col - INTERVAL 60 MINUTE
-- =====================================================================


-- =====================================================================
-- MODULE 1: BANKING TRANSACTION ANALYSIS
-- =====================================================================

-- 1.1 Headline KPIs
SELECT COUNT(*)                         AS total_transactions,
       ROUND(SUM(amount), 2)            AS total_value,
       ROUND(AVG(amount), 2)            AS avg_txn_value,
       COUNT(DISTINCT account_id)       AS active_accounts
FROM transactions;

-- 1.2 Volume and value by transaction type
SELECT txn_type,
       COUNT(*)                                                   AS txn_count,
       ROUND(SUM(amount), 0)                                      AS total_value,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM transactions), 1) AS pct_of_count
FROM transactions
GROUP BY txn_type
ORDER BY total_value DESC;

-- 1.3 Channel mix (digital adoption)
SELECT channel,
       COUNT(*)                AS txn_count,
       ROUND(SUM(amount), 0)   AS total_value,
       ROUND(AVG(amount), 0)   AS avg_value
FROM transactions
GROUP BY channel
ORDER BY txn_count DESC;

-- 1.4 Peak hours
SELECT CAST(strftime('%H', txn_datetime) AS INT) AS hour_of_day,
       COUNT(*) AS txn_count
FROM transactions
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- 1.5 Branch performance
SELECT b.branch_name, b.region,
       COUNT(t.txn_id)            AS txn_count,
       ROUND(SUM(t.amount), 0)    AS total_value
FROM transactions t
JOIN accounts a  ON a.account_id = t.account_id
JOIN branches b  ON b.branch_id  = a.branch_id
GROUP BY b.branch_name, b.region
ORDER BY total_value DESC;


-- =====================================================================
-- MODULE 2: CUSTOMER ACCOUNT ANALYSIS
-- =====================================================================

-- 2.1 Account type and status distribution
SELECT account_type, status, COUNT(*) AS accounts
FROM accounts
GROUP BY account_type, status
ORDER BY account_type, accounts DESC;

-- 2.2 Customer segments by age band and occupation
SELECT CASE WHEN age < 25 THEN '18-24'
            WHEN age < 35 THEN '25-34'
            WHEN age < 50 THEN '35-49'
            WHEN age < 60 THEN '50-59'
            ELSE '60+' END            AS age_band,
       occupation,
       COUNT(*)                       AS customers,
       ROUND(AVG(monthly_income), 0)  AS avg_income,
       ROUND(AVG(credit_score), 0)    AS avg_credit_score
FROM customers
GROUP BY age_band, occupation
ORDER BY age_band, customers DESC;

-- 2.3 Top 10 customers by transaction value (relationship value)
SELECT c.customer_id, c.customer_name, c.occupation,
       COUNT(t.txn_id)           AS txns,
       ROUND(SUM(t.amount), 0)   AS total_value
FROM customers c
JOIN accounts a     ON a.customer_id = c.customer_id
JOIN transactions t ON t.account_id  = a.account_id
GROUP BY c.customer_id, c.customer_name, c.occupation
ORDER BY total_value DESC
LIMIT 10;

-- 2.4 Products per customer (cross-sell opportunity)
SELECT products_held, COUNT(*) AS customers
FROM (
    SELECT c.customer_id,
           COUNT(DISTINCT a.account_type) + (CASE WHEN COUNT(DISTINCT l.loan_id) > 0 THEN 1 ELSE 0 END) AS products_held
    FROM customers c
    LEFT JOIN accounts a ON a.customer_id = c.customer_id
    LEFT JOIN loans l    ON l.customer_id = c.customer_id
    GROUP BY c.customer_id
) x
GROUP BY products_held
ORDER BY products_held;


-- =====================================================================
-- MODULE 3: LOAN AND EMI ANALYSIS
-- =====================================================================

-- 3.1 Loan portfolio by type
SELECT loan_type,
       COUNT(*)                         AS loans,
       ROUND(SUM(principal), 0)         AS total_disbursed,
       ROUND(AVG(interest_rate), 2)     AS avg_rate,
       SUM(CASE WHEN loan_status = 'Defaulted (NPA)' THEN 1 ELSE 0 END) AS npa_loans,
       ROUND(100.0 * SUM(CASE WHEN loan_status = 'Defaulted (NPA)' THEN principal ELSE 0 END)
             / SUM(principal), 2)       AS gross_npa_pct
FROM loans
GROUP BY loan_type
ORDER BY total_disbursed DESC;

-- 3.2 EMI collection efficiency by month
SELECT strftime('%Y-%m', due_date)                        AS month,
       ROUND(SUM(emi_amount), 0)                          AS emi_due,
       ROUND(SUM(amount_paid), 0)                         AS emi_collected,
       ROUND(100.0 * SUM(amount_paid) / SUM(emi_amount), 2) AS collection_efficiency_pct,
       SUM(CASE WHEN payment_status = 'Late'   THEN 1 ELSE 0 END) AS late,
       SUM(CASE WHEN payment_status = 'Missed' THEN 1 ELSE 0 END) AS missed
FROM emi_payments
WHERE due_date >= '2024-01-01'
GROUP BY month
ORDER BY month;

-- 3.3 Default rate by credit-score band (risk validation)
SELECT CASE WHEN c.credit_score < 600 THEN '<600'
            WHEN c.credit_score < 650 THEN '600-649'
            WHEN c.credit_score < 700 THEN '650-699'
            WHEN c.credit_score < 750 THEN '700-749'
            ELSE '750+' END                     AS score_band,
       COUNT(*)                                 AS loans,
       ROUND(100.0 * AVG(CASE WHEN l.loan_status = 'Defaulted (NPA)' THEN 1.0 ELSE 0 END), 2) AS default_rate_pct
FROM loans l
JOIN customers c ON c.customer_id = l.customer_id
GROUP BY score_band
ORDER BY score_band;

-- 3.4 Loans currently at risk: 1-2 missed EMIs in the latest 3 dues (early warning, not yet NPA)
WITH ranked AS (
    SELECT e.*, ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY due_date DESC) AS rn
    FROM emi_payments e
)
SELECT l.loan_id, l.customer_id, l.loan_type, l.emi_amount,
       SUM(CASE WHEN r.payment_status = 'Missed' THEN 1 ELSE 0 END) AS missed_last_3,
       SUM(CASE WHEN r.payment_status = 'Late'   THEN 1 ELSE 0 END) AS late_last_3
FROM ranked r
JOIN loans l ON l.loan_id = r.loan_id
WHERE r.rn <= 3 AND l.loan_status = 'Active'
GROUP BY l.loan_id, l.customer_id, l.loan_type, l.emi_amount
HAVING missed_last_3 BETWEEN 1 AND 2 OR late_last_3 >= 2
ORDER BY missed_last_3 DESC, late_last_3 DESC;


-- =====================================================================
-- MODULE 4: DEPOSIT AND WITHDRAWAL ANALYSIS
-- =====================================================================

-- 4.1 Monthly deposits vs withdrawals and net flow
SELECT strftime('%Y-%m', txn_datetime) AS month,
       ROUND(SUM(CASE WHEN txn_type = 'Deposit' THEN amount ELSE 0 END), 0)  AS deposits,
       ROUND(SUM(CASE WHEN txn_type <> 'Deposit' THEN amount ELSE 0 END), 0) AS outflows,
       ROUND(SUM(CASE WHEN txn_type = 'Deposit' THEN amount ELSE -amount END), 0) AS net_flow
FROM transactions
GROUP BY month
ORDER BY month;

-- 4.2 Cash vs digital deposits
SELECT CASE WHEN channel IN ('Branch', 'Cash Deposit Machine') THEN 'Cash / Branch' ELSE 'Digital' END AS mode,
       COUNT(*) AS deposits, ROUND(SUM(amount), 0) AS value
FROM transactions
WHERE txn_type = 'Deposit'
GROUP BY mode;

-- 4.3 ATM withdrawal pattern by weekday (0 = Sunday)
SELECT CAST(strftime('%w', txn_datetime) AS INT) AS weekday,
       COUNT(*) AS withdrawals, ROUND(AVG(amount), 0) AS avg_amount
FROM transactions
WHERE txn_type = 'Withdrawal' AND channel = 'ATM'
GROUP BY weekday
ORDER BY weekday;


-- =====================================================================
-- MODULE 5: FINANCIAL TREND ANALYSIS
-- =====================================================================

-- 5.1 Month-on-month growth in transaction value (window function)
WITH m AS (
    SELECT strftime('%Y-%m', txn_datetime) AS month, SUM(amount) AS value
    FROM transactions GROUP BY month
)
SELECT month,
       ROUND(value, 0) AS value,
       ROUND(100.0 * (value - LAG(value) OVER (ORDER BY month)) / LAG(value) OVER (ORDER BY month), 2) AS mom_growth_pct,
       ROUND(AVG(value) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 0) AS rolling_3m_avg
FROM m
ORDER BY month;

-- 5.2 Quarterly loan disbursals
SELECT strftime('%Y', disbursal_date) || '-Q' || ((CAST(strftime('%m', disbursal_date) AS INT) + 2) / 3) AS quarter,
       COUNT(*) AS loans, ROUND(SUM(principal), 0) AS disbursed
FROM loans
WHERE disbursal_date >= '2024-01-01'
GROUP BY quarter
ORDER BY quarter;

-- 5.3 Year-over-year by region
SELECT b.region,
       ROUND(SUM(CASE WHEN strftime('%Y', t.txn_datetime) = '2024' THEN t.amount ELSE 0 END), 0) AS value_2024,
       ROUND(SUM(CASE WHEN strftime('%Y', t.txn_datetime) = '2025' THEN t.amount ELSE 0 END), 0) AS value_2025
FROM transactions t
JOIN accounts a ON a.account_id = t.account_id
JOIN branches b ON b.branch_id = a.branch_id
GROUP BY b.region;


-- =====================================================================
-- UNUSUAL TRANSACTION PATTERNS (rule-based detection in SQL)
-- =====================================================================

-- U1 High-value outliers: > 5x the account's own average AND > Rs 1 lakh
WITH stats AS (
    SELECT account_id, AVG(amount) AS avg_amt FROM transactions GROUP BY account_id
)
SELECT t.txn_id, t.account_id, t.txn_datetime, t.txn_type, t.amount,
       ROUND(t.amount / s.avg_amt, 1) AS times_avg
FROM transactions t
JOIN stats s ON s.account_id = t.account_id
WHERE t.amount > 5 * s.avg_amt AND t.amount > 100000
ORDER BY times_avg DESC;

-- U2 Velocity: 5+ transactions on one account within 60 minutes
SELECT t1.account_id, t1.txn_id, t1.txn_datetime,
       COUNT(*) AS txns_in_next_60min
FROM transactions t1
JOIN transactions t2
  ON t2.account_id = t1.account_id
 AND t2.txn_datetime BETWEEN t1.txn_datetime AND datetime(t1.txn_datetime, '+60 minutes')
GROUP BY t1.account_id, t1.txn_id, t1.txn_datetime
HAVING COUNT(*) >= 5
ORDER BY txns_in_next_60min DESC;

-- U3 Odd-hour high value: between 00:00 and 04:59, above Rs 1 lakh
SELECT txn_id, account_id, txn_datetime, txn_type, channel, amount
FROM transactions
WHERE CAST(strftime('%H', txn_datetime) AS INT) < 5 AND amount > 100000
ORDER BY amount DESC;

-- U4 Structuring: 3+ cash deposits of Rs 45,000-49,999 within 7 days (just under the Rs 50k PAN threshold)
SELECT account_id, COUNT(*) AS near_threshold_deposits,
       MIN(txn_datetime) AS first_seen, MAX(txn_datetime) AS last_seen,
       ROUND(SUM(amount), 0) AS total
FROM transactions
WHERE txn_type = 'Deposit'
  AND channel IN ('Cash Deposit Machine', 'Branch')
  AND amount BETWEEN 45000 AND 49999
GROUP BY account_id
HAVING COUNT(*) >= 3 AND julianday(MAX(txn_datetime)) - julianday(MIN(txn_datetime)) <= 7;

-- U5 Dormant accounts with large activity
SELECT t.txn_id, t.account_id, a.status, t.txn_datetime, t.txn_type, t.amount
FROM transactions t
JOIN accounts a ON a.account_id = t.account_id
WHERE a.status = 'Dormant' AND t.amount > 100000
ORDER BY t.amount DESC;
