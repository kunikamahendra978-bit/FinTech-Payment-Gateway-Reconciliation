# FinTech Payment Gateway Reconciliation & Leakage Audit Engine

### Key Findings (1,000 Transactions Audited)
* **Total Gross Merchandise Value (GMV):** ₹4.00M
* **Net Bank Settled Amount:** ₹3.08M
* **Total Financial Leakage Detected:** **₹299.68K**
  * **Gateway Breakdown:** Razorpay (₹120.43K), Cashfree (₹103.11K), PayU (₹76.14K)
  * **Root Causes:** Unsettled Cash (Missing Bank Credits), Ghost Refunds (Delivered + Refunded), and MDR Fee Overcharges
* **Working Capital Blocked (>T+2 SLA):** **₹1.91M** across delayed bank settlements

### Tech Stack
* **Excel:** Relational dataset simulation and conditional anomaly injection
* **MySQL:** Data modeling, multi-table `LEFT JOIN` reconciliation view (`vw_reconciliation_master`), `CTEs`, `CASE WHEN` audit logic
* **Power BI:** Custom DAX measures (`Total Leakage`, `Blocked Cash >T+2`), interactive 2-page executive dashboarding

### Dashboard Preview
**Page 1: Executive Leakage Overview**
![Executive Dashboard](dashboard_page1.png)

**Page 2: Transaction Drill-Down & Audit Exception Log**
![Transaction Drill-Down](dashboard_page2.png)
