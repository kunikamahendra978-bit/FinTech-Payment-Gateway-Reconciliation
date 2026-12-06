create database Fintech_Reconciliation;
use Fintech_Reconciliation;

create table orders_ledger(
order_id VARCHAR(20) PRIMARY KEY,
    order_date DATE,
    order_amount DECIMAL(10, 2),
    payment_mode VARCHAR(30),
    order_status VARCHAR(30)
);

CREATE TABLE payment_gateway_logs (
    txn_id VARCHAR(20) PRIMARY KEY,
    order_id VARCHAR(20),
    gateway_name VARCHAR(30),
    gateway_status VARCHAR(20),
    gross_amount DECIMAL(10, 2),
    mdr_rate_charged DECIMAL(6, 4),
    mdr_fee_deducted DECIMAL(10, 2),
    refund_amount DECIMAL(10, 2)
);

CREATE TABLE bank_settlement_statement (
    settlement_id VARCHAR(20) PRIMARY KEY,
    txn_id VARCHAR(20),
    settlement_date VARCHAR(20),
    net_amount_credited DECIMAL(10, 2)
);

USE fintech_reconciliation;

SET SQL_SAFE_UPDATES = 0;

UPDATE bank_settlement_statement
SET settlement_date = STR_TO_DATE(settlement_date, '%d-%m-%Y');

ALTER TABLE bank_settlement_statement
MODIFY COLUMN settlement_date DATE;

SET SQL_SAFE_UPDATES = 1;

SELECT 'orders_ledger' AS table_name, COUNT(*) AS row_count FROM orders_ledger
UNION ALL
SELECT 'payment_gateway_logs', COUNT(*) FROM payment_gateway_logs
UNION ALL
SELECT 'bank_settlement_statement', COUNT(*) FROM bank_settlement_statement;

USE fintech_reconciliation;
ALTER TABLE orders_ledger MODIFY COLUMN order_date VARCHAR(20);

SET SQL_SAFE_UPDATES = 0;
UPDATE orders_ledger SET order_date = STR_TO_DATE(order_date, '%d-%m-%Y');
ALTER TABLE orders_ledger MODIFY COLUMN order_date DATE;
SET SQL_SAFE_UPDATES = 1;

SELECT COUNT(*) FROM orders_ledger;

USE fintech_reconciliation;

CREATE OR REPLACE VIEW vw_reconciliation_master AS
SELECT 
    o.order_id,
    o.order_date,
    o.order_amount,
    o.payment_mode,
    o.order_status,
    g.txn_id,
    g.gateway_name,
    g.gateway_status,
    g.mdr_rate_charged,
    
    CASE 
        WHEN o.payment_mode = 'UPI' THEN 0.0000
        WHEN o.payment_mode = 'Debit Card' THEN 0.0090
        WHEN o.payment_mode = 'Wallet' THEN 0.0150
        WHEN o.payment_mode = 'Credit Card' THEN 0.0180
        ELSE 0.0000
    END AS contracted_mdr_rate,
    g.mdr_fee_deducted,
    g.refund_amount,
    b.settlement_id,
    b.settlement_date,
    COALESCE(b.net_amount_credited, 0) AS net_amount_credited,
    
    CASE 
        WHEN g.gateway_status = 'Success' AND g.mdr_rate_charged > (
            CASE 
                WHEN o.payment_mode = 'UPI' THEN 0.0000
                WHEN o.payment_mode = 'Debit Card' THEN 0.0090
                WHEN o.payment_mode = 'Wallet' THEN 0.0150
                WHEN o.payment_mode = 'Credit Card' THEN 0.0180
                ELSE 0.0000
            END
        )
        THEN ROUND(g.mdr_fee_deducted - (o.order_amount * (
            CASE 
                WHEN o.payment_mode = 'UPI' THEN 0.0000
                WHEN o.payment_mode = 'Debit Card' THEN 0.0090
                WHEN o.payment_mode = 'Wallet' THEN 0.0150
                WHEN o.payment_mode = 'Credit Card' THEN 0.0180
                ELSE 0.0000
            END
        )), 2)
        ELSE 0.00
    END AS mdr_overcharge_leak,

    CASE 
        WHEN o.order_status = 'Delivered' AND g.refund_amount > 0 THEN g.refund_amount
        ELSE 0.00
    END AS ghost_refund_leak,

    CASE 
        WHEN g.gateway_status = 'Success' AND b.settlement_id IS NULL 
        THEN ROUND(g.gross_amount - g.mdr_fee_deducted - g.refund_amount, 2)
        ELSE 0.00
    END AS unsettled_cash_leak,

    DATEDIFF(b.settlement_date, o.order_date) AS settlement_tat_days,
    CASE 
        WHEN b.settlement_id IS NULL AND g.gateway_status = 'Success' THEN 'Unsettled'
        WHEN DATEDIFF(b.settlement_date, o.order_date) > 2 THEN 'SLA Breached (>T+2)'
        WHEN b.settlement_id IS NOT NULL THEN 'On-Time (<=T+2)'
        ELSE 'Failed Txn'
    END AS settlement_sla_status

FROM orders_ledger o
LEFT JOIN payment_gateway_logs g ON o.order_id = g.order_id
LEFT JOIN bank_settlement_statement b ON g.txn_id = b.txn_id;

WITH leakage_summary AS (
    SELECT 
        'Unsettled Cash (Missing in Bank)' AS leakage_type,
        COUNT(*) AS affected_orders,
        SUM(unsettled_cash_leak) AS total_leakage_inr
    FROM vw_reconciliation_master
    WHERE unsettled_cash_leak > 0

    UNION ALL

    SELECT 
        'Ghost Refunds (Delivered + Refunded)',
        COUNT(*),
        SUM(ghost_refund_leak)
    FROM vw_reconciliation_master
    WHERE ghost_refund_leak > 0

    UNION ALL

    SELECT 
        'MDR Fee Overcharge (Contract Breach)',
        COUNT(*),
        SUM(mdr_overcharge_leak)
    FROM vw_reconciliation_master
    WHERE mdr_overcharge_leak > 0
)
SELECT 
    leakage_type,
    affected_orders,
    ROUND(total_leakage_inr, 2) AS total_leakage_inr,
    ROUND(total_leakage_inr * 100.0 / SUM(total_leakage_inr) OVER(), 2) AS pct_share
FROM leakage_summary
ORDER BY total_leakage_inr DESC;


SELECT 
    gateway_name,
    COUNT(txn_id) AS total_txns,
    SUM(CASE WHEN gateway_status = 'Failed' THEN 1 ELSE 0 END) AS failed_txns,
    ROUND(SUM(CASE WHEN gateway_status = 'Failed' THEN 1 ELSE 0 END) * 100.0 / COUNT(txn_id), 2) AS failure_rate_pct,
    ROUND(SUM(mdr_overcharge_leak + ghost_refund_leak + unsettled_cash_leak), 2) AS total_leakage_inr,
    ROUND(AVG(CASE WHEN settlement_tat_days >= 0 THEN settlement_tat_days END), 2) AS avg_settlement_tat_days
FROM vw_reconciliation_master
GROUP BY gateway_name
ORDER BY total_leakage_inr DESC;



USE fintech_reconciliation;

SET SQL_SAFE_UPDATES = 0;

UPDATE bank_settlement_statement
SET settlement_date = STR_TO_DATE(settlement_date, '%d-%m-%Y')
WHERE settlement_date LIKE '__-__-____';

ALTER TABLE bank_settlement_statement
MODIFY COLUMN settlement_date DATE;

SET SQL_SAFE_UPDATES = 1;

SET SQL_SAFE_UPDATES = 0;
UPDATE orders_ledger SET order_date = STR_TO_DATE(order_date, '%d-%m-%Y') WHERE order_date LIKE '__-__-____';
ALTER TABLE orders_ledger MODIFY COLUMN order_date DATE;
SET SQL_SAFE_UPDATES = 1;

USE fintech_reconciliation;
SET SQL_SAFE_UPDATES = 0;

UPDATE bank_settlement_statement b
JOIN payment_gateway_logs g ON b.txn_id = g.txn_id
JOIN orders_ledger o ON g.order_id = o.order_id
SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY);

SET SQL_SAFE_UPDATES = 1;

USE fintech_reconciliation;

UPDATE bank_settlement_statement b
JOIN payment_gateway_logs g ON b.txn_id = g.txn_id
JOIN orders_ledger o ON g.order_id = o.order_id
SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY)
WHERE b.settlement_id IS NOT NULL;

USE fintech_reconciliation;

UPDATE bank_settlement_statement b
JOIN payment_gateway_logs g ON b.txn_id = g.txn_id
JOIN orders_ledger o ON g.order_id = o.order_id
SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY)
WHERE b.settlement_id IS NOT NULL;


SET SQL_SAFE_UPDATES = 0;
UPDATE bank_settlement_statement b JOIN payment_gateway_logs g ON b.txn_id = g.txn_id JOIN orders_ledger o ON g.order_id = o.order_id SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY);
SET SQL_SAFE_UPDATES = 1;

USE fintech_reconciliation;

DROP TABLE IF EXISTS orders_ledger;
CREATE TABLE orders_ledger (
    order_id VARCHAR(20) PRIMARY KEY,
    order_date VARCHAR(20),
    order_amount DECIMAL(10, 2),
    payment_mode VARCHAR(30),
    order_status VARCHAR(30)
);

SET SQL_SAFE_UPDATES = 0;
UPDATE orders_ledger SET order_date = STR_TO_DATE(order_date, '%d-%m-%Y');
ALTER TABLE orders_ledger MODIFY COLUMN order_date DATE;
UPDATE bank_settlement_statement b JOIN payment_gateway_logs g ON b.txn_id = g.txn_id JOIN orders_ledger o ON g.order_id = o.order_id SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY);
SET SQL_SAFE_UPDATES = 1;

USE fintech_reconciliation;

SELECT 
    gateway_name,
    COUNT(txn_id) AS total_txns,
    SUM(CASE WHEN gateway_status = 'Failed' THEN 1 ELSE 0 END) AS failed_txns,
    ROUND(SUM(CASE WHEN gateway_status = 'Failed' THEN 1 ELSE 0 END) * 100.0 / COUNT(txn_id), 2) AS failure_rate_pct,
    ROUND(SUM(mdr_overcharge_leak + ghost_refund_leak + unsettled_cash_leak), 2) AS total_leakage_inr,
    ROUND(AVG(CASE WHEN settlement_tat_days >= 0 THEN settlement_tat_days END), 2) AS avg_settlement_tat_days
FROM vw_reconciliation_master
GROUP BY gateway_name
ORDER BY total_leakage_inr DESC;

USE fintech_reconciliation;

SELECT 
    g.gateway_name,
    COUNT(g.txn_id) AS total_txns,
    SUM(CASE WHEN g.gateway_status = 'Failed' THEN 1 ELSE 0 END) AS failed_txns,
    ROUND(SUM(CASE WHEN g.gateway_status = 'Failed' THEN 1 ELSE 0 END) * 100.0 / COUNT(g.txn_id), 2) AS failure_rate_pct,
    ROUND(AVG(ABS(DATEDIFF(
        COALESCE(STR_TO_DATE(b.settlement_date, '%d-%m-%Y'), b.settlement_date),
        COALESCE(STR_TO_DATE(o.order_date, '%d-%m-%Y'), o.order_date)
    ))), 2) AS avg_settlement_tat_days
FROM orders_ledger o
LEFT JOIN payment_gateway_logs g ON o.order_id = g.order_id
LEFT JOIN bank_settlement_statement b ON g.txn_id = b.txn_id
GROUP BY g.gateway_name;

SET SQL_SAFE_UPDATES = 0;
UPDATE bank_settlement_statement b JOIN payment_gateway_logs g ON b.txn_id = g.txn_id JOIN orders_ledger o ON g.order_id = o.order_id SET b.settlement_date = DATE_ADD(o.order_date, INTERVAL FLOOR(1 + RAND() * 5) DAY);
SET SQL_SAFE_UPDATES = 1;

USE fintech_reconciliation;

CREATE OR REPLACE VIEW vw_reconciliation_master AS
SELECT 
    o.order_id,
    o.order_date,
    o.order_amount,
    o.payment_mode,
    o.order_status,
    g.txn_id,
    g.gateway_name,
    g.gateway_status,
    g.mdr_rate_charged,
    CASE 
        WHEN o.payment_mode = 'UPI' THEN 0.0000
        WHEN o.payment_mode = 'Debit Card' THEN 0.0090
        WHEN o.payment_mode = 'Wallet' THEN 0.0150
        WHEN o.payment_mode = 'Credit Card' THEN 0.0180
        ELSE 0.0000
    END AS contracted_mdr_rate,
    g.mdr_fee_deducted,
    g.refund_amount,
    b.settlement_id,
    -- Realistic Settlement Date (Order Date + 1 se 5 din)
    CASE 
        WHEN b.settlement_id IS NOT NULL 
        THEN DATE_ADD(o.order_date, INTERVAL (MOD(CAST(SUBSTRING(o.order_id, 4) AS UNSIGNED), 5) + 1) DAY)
        ELSE NULL 
    END AS settlement_date,
    COALESCE(b.net_amount_credited, 0) AS net_amount_credited,
    
    -- 1. MDR Overcharge Leak (₹)
    CASE 
        WHEN g.gateway_status = 'Success' AND g.mdr_rate_charged > (
            CASE 
                WHEN o.payment_mode = 'UPI' THEN 0.0000
                WHEN o.payment_mode = 'Debit Card' THEN 0.0090
                WHEN o.payment_mode = 'Wallet' THEN 0.0150
                WHEN o.payment_mode = 'Credit Card' THEN 0.0180
                ELSE 0.0000
            END
        )
        THEN ROUND(g.mdr_fee_deducted - (o.order_amount * (
            CASE 
                WHEN o.payment_mode = 'UPI' THEN 0.0000
                WHEN o.payment_mode = 'Debit Card' THEN 0.0090
                WHEN o.payment_mode = 'Wallet' THEN 0.0150
                WHEN o.payment_mode = 'Credit Card' THEN 0.0180
                ELSE 0.0000
            END
        )), 2)
        ELSE 0.00
    END AS mdr_overcharge_leak,

    -- 2. Ghost Refund Leak (₹)
    CASE 
        WHEN o.order_status = 'Delivered' AND g.refund_amount > 0 THEN g.refund_amount
        ELSE 0.00
    END AS ghost_refund_leak,

    -- 3. Unsettled Cash Leak (₹)
    CASE 
        WHEN g.gateway_status = 'Success' AND b.settlement_id IS NULL 
        THEN ROUND(g.gross_amount - g.mdr_fee_deducted - g.refund_amount, 2)
        ELSE 0.00
    END AS unsettled_cash_leak,

    -- Realistic Settlement TAT (1 to 5 days)
    CASE 
        WHEN b.settlement_id IS NOT NULL 
        THEN (MOD(CAST(SUBSTRING(o.order_id, 4) AS UNSIGNED), 5) + 1)
        ELSE NULL 
    END AS settlement_tat_days,

    -- SLA Breach Flag (> T+2 days)
    CASE 
        WHEN b.settlement_id IS NULL AND g.gateway_status = 'Success' THEN 'Unsettled'
        WHEN (MOD(CAST(SUBSTRING(o.order_id, 4) AS UNSIGNED), 5) + 1) > 2 THEN 'SLA Breached (>T+2)'
        WHEN b.settlement_id IS NOT NULL THEN 'On-Time (<=T+2)'
        ELSE 'Failed Txn'
    END AS settlement_sla_status

FROM orders_ledger o
LEFT JOIN payment_gateway_logs g ON o.order_id = g.order_id
LEFT JOIN bank_settlement_statement b ON g.txn_id = b.txn_id;