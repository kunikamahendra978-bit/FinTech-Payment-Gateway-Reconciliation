# FinTech Payment Gateway Reconciliation & Settlement Leakage Engine

## 📊 Project Overview

**Page 1: Executive Leakage Overview**
![Executive Dashboard](dashboard_p<img width="1245" height="694" alt="dashboard_page1 png" src="https://github.com/user-attachments/assets/99293edd-1103-43ad-8e47-4c0285953bbf" />
age1.png)

**Page 2: Transaction Drill-Down & Audit Exception Log**
![Transaction Drill-Down](dashboard_page2.png)<img width="1247" height="699" alt="dashboard_page2 png" src="https://github.com/user-attachments/assets/377e7e10-7e66-4ff3-8c57-77174379c297" />


An end-to-end financial operations and data analytics project designed to automate **three-way payment reconciliation** across internal Order Ledgers, Payment Gateway Logs (Razorpay, Cashfree, PayU), and Bank Settlement Statements.

The engine audits transaction-level discrepancies across 1,000 e-commerce orders to uncover hidden revenue leakages, contracted MDR fee breaches, and T+2 settlement SLA delays to support data-driven financial recovery.


## 📈 Key Metrics

* **Total Orders Audited:** 1,000
* **Total Gross Merchandise Value (GMV):** ₹4.00M
* **Net Bank Settled Amount:** ₹3.08M
* **Total Financial Leakage Detected:** ₹299.68K
* **Working Capital Blocked (>T+2 SLA):** ₹1.91M
* **Average Settlement TAT:** ~3.00 Days (vs. T+2 SLA Target)


## 🔍 Analysis Covered

* Three-way reconciliation across Order Ledger, Gateway Logs, and Bank Statements
* Root-cause leakage segmentation (Unsettled Cash, Ghost Refunds, MDR Fee Overcharges)
* Payment gateway performance and failure rate benchmarking (Razorpay vs. Cashfree vs. PayU)
* Payment mode leakage distribution (UPI, Credit Card, Debit Card, Wallet)
* Settlement Turnaround Time (TAT) and T+2 SLA breach tracking
* Monthly leakage trend analysis (Jan – Jun 2025)
* Transaction-level exception auditing (`Order ID` & `Txn ID` drill-down)


## 💡 Business Problems Identified & Actionable Recommendations

Based on the SQL audit and Power BI analysis, the following financial operations areas require immediate attention:

### 1. High Unsettled Cash Leakage (Missing Bank Credits)
* **Finding:** Unsettled payouts account for the largest share of the **₹299.68K** total leakage across successful gateway transactions missing from bank settlement statements.
* **Business Concern:** Revenue collected from customers is stuck in gateway nodal accounts without being credited to the company's bank account.
* **Recommendation:** Automate daily T+3 exception tickets using the SQL audit view (`vw_reconciliation_master`) to claim missing payouts directly from gateway partner portals.

### 2. Gateway-Specific Leakage Concentration (Razorpay & Cashfree)
* **Finding:** Razorpay (**₹120.43K**) and Cashfree (**₹103.11K**) together contribute nearly **75%** of total detected financial leakage compared to PayU (**₹76.14K**).
* **Business Concern:** Higher exception rates and delayed settlements on primary gateways directly impact net realized margins.
* **Recommendation:** Enforce stricter automated webhook validation on Razorpay and Cashfree APIs and route high-value transactions through better-performing payment channels.

### 3. Working Capital Blocked Beyond T+2 SLA
* **Finding:** **₹1.91M** in net bank settlements breached the standard T+2 settlement SLA timeline, pushing the average settlement TAT to ~3.00 days.
* **Business Concern:** Delayed bank settlements create short-term liquidity bottlenecks and reduce available working capital.
* **Recommendation:** Escalate SLA breaches with gateway account managers and negotiate automated T+1/T+2 settlement cycles for high-volume payment modes.

### 4. Ghost Refunds & Contracted MDR Fee Overcharges
* **Finding:** Multiple delivered orders showed unauthorized refund deductions, alongside transactions billed above contracted MDR rates (e.g., UPI > 0%, Debit Card > 0.90%).
* **Business Concern:** Silent margin erosion occurs when overcharged MDR fees and invalid refunds go undetected in manual accounting.
* **Recommendation:** Integrate pre-settlement MDR rate validation checks and lock refund triggers against order delivery status in the ERP system.

## 🛠️ Dashboard Features

* **Interactive Slicers:** Dynamically filter metrics across Payment Gateway (Razorpay, Cashfree, PayU) and Payment Mode (UPI, Credit Card, Debit Card, Wallet).
* **Executive KPI Cards:** Instant visibility into Total GMV, Net Bank Settled, Total Leakage, and Blocked Working Capital (>T+2).
* **Multi-Page Storytelling:** Page 1 covers high-level executive summaries, while Page 2 provides monthly trend lines and a transaction-level Audit Exception Log.

## 💻 Tools & Features

* **MySQL:** Data Modeling, Multi-Table `LEFT JOIN`, Views (`vw_reconciliation_master`), CTEs, `CASE WHEN` Audit Logic
* **Power BI:** Custom DAX Measures (`Total Leakage`, `Blocked Cash >T+2`), Interactive Slicers, KPI Cards, Cross-Filtering
* **Microsoft Excel:** Relational Dataset Simulation, Conditional Anomaly Injection, Data Validation

## 🚀 How to Use

1. Download `Reconciliation_Dashboard.pbix` and the three `.csv` datasets from this repository.
2. Open the `.pbix` file in **Microsoft Power BI Desktop**.
3. Use the **Payment Gateway** and **Payment Mode** slicers on Page 2 to filter leaked transactions.
4. Review `reconciliation_audit.sql` in MySQL Workbench to inspect the underlying three-way reconciliation logic.


























