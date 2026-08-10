# AdventureWorks 2025 — Sales & Profitability Investigation

An **End-to-End Business Intelligence project** built from the AdventureWorks2025 OLTP database, transforming transactional data into a Power BI analytical model and interactive report focused on sales performance, channel comparison, and profitability investigation.

---

## Table of Contents

- [Project Overview & Business Objective](#project-overview--business-objective)
- [Challenges](#challenges)
- [Used Tools](#used-tools)
- [Measures](#measures)
- [Data Modeling](#data-modeling)
- [Dashboard Overview](#dashboard-overview)
  - [01 — Executive](#01--executive)
  - [02 — Profitability Investigation](#02--profitability-investigation)
  - [03 — Channel Performance](#03--channel-performance)
- [Data Source](#data-source)
- [Author](#author)
- [Closing Note](#closing-note)

---

## Project Overview & Business Objective

This project analyzes sales and profitability data from **AdventureWorks2025** with the objective of understanding overall business performance and investigating an identified profitability issue within the Sales Representative channel.

Rather than treating the report as a purely exploratory dashboard, the analysis follows a structured path from **business performance → anomaly detection → investigation → root cause identification**.

The final report compares Sales Representative and Online channels, evaluates revenue and profitability across time and product categories, and investigates the drivers behind negative margins.

---

## Challenges

- Working directly with an **OLTP relational database** required understanding the underlying transactional schema and its relationships before building the analytical model.
- Performing **Denormalization** through SQL Views to transform normalized transactional structures into analysis-ready fact and dimension tables.
- Designing the model around **two fact tables** with different grains while avoiding double-counting, particularly for order-level measures such as freight, tax, and total due.
- Building a **Star Schema** suitable for Power BI rather than relying on the original OLTP structure.
- Validating the SQL Views and checking for issues such as duplicate dimension keys and grain mismatches before loading the model into Power BI.
- Investigating a profitability anomaly rather than stopping at descriptive reporting: negative margins were traced from the Sales Representative channel to Bikes, then to Road Bikes and Touring Bikes, and finally to a pricing-versus-cost issue.
- Handling cross-fact filtering: Sales Channel initially existed in both fact tables, so a dedicated Sales Channel dimension was introduced to provide consistent filtering across the model.

---

## Used Tools

| Tool | Purpose |
|---|---|
| **SQL Server** | Database restoration, schema exploration, data extraction, Denormalization, Views, and validation |
| **Power BI** | Data modeling, interactive reporting, visualization, and analysis |
| **DAX** | Measures, KPIs, Time Intelligence, profitability calculations, and dynamic insights |

---

## Measures

The main measures were organized in Power BI as follows:

```text
_Calculations/
│
├── Executive 📊
│   ├── Average Order Value
│   ├── Gross Margin %
│   ├── Gross Profit
│   ├── Order Count
│   ├── YOY Sales Growth %
│   └── YTD Sales
│
├── Profitability Investigation
│   ├── Average of EstimatedUnitCost
│   ├── Average Unit Price
│   ├── Cost vs Price Gap
│   └── Key Finding: Reseller Margin Erosion
│
├── Total
│   ├── Total Cost
│   ├── Total Due
│   ├── Total Revenues
│   └── Total Revenues PY
│
└── VS Last Year 📅
    ├── VS Last Year AOV
    ├── VS Last Year GM%
    ├── VS Last Year GP
    ├── VS Last Year OC
    └── VS Last Year Rev
```

These measures support executive KPIs, profitability investigation, channel analysis, and year-over-year performance comparison.

---

## Data Modeling

The project started by restoring the **AdventureWorks2025 OLTP database** into SQL Server and reviewing the source schema and relationships to understand the transactional structure.

The normalized OLTP data was then **Denormalized** through SQL Views designed specifically for the analytical model. The Views were structured around the required **fact and dimension tables**, rather than reproducing the original transactional schema.

The resulting model uses a **Star Schema with two fact tables**, allowing order-level and sales-line-level information to be analyzed without creating grain-related double counting.

After validating the Views and their keys, the model was connected to Power BI and the appropriate relationships were established. A dedicated `Dim_Date` table was then created and connected to both fact tables to support consistent date filtering and **Time Intelligence**.

During development, a cross-fact filtering issue was identified with Sales Channel. Because the channel attribute existed independently in the two fact tables, filtering one fact table did not consistently affect the other. A dedicated Sales Channel dimension was therefore introduced and related to both fact tables, providing a single filtering path across the model.

### Before Denormalization

![Before Denormalization](./docs/BeforDenormalization.png)

### After Denormalization & Modeling

![After Denormalization & Modeling](./docs/AfterDenormalization&Modeling.png)

---

# Dashboard Overview

The Power BI report consists of three analytical pages. The pages are intentionally structured as a progression from **executive overview → profitability investigation → channel comparison**.

---

## 1 — Executive

![Executive](./images/01.png)

This page provides an executive summary of the company's sales and profitability performance. It is designed to answer the question:

> **How is the business performing, and where should management look for further investigation?**

### What this page shows

- Total Revenue and prior-year comparison
- Gross Profit and Gross Margin %
- Average Order Value and Order Count
- Year-over-Year and YTD performance
- Cumulative revenue development over time
- Monthly revenue and YoY growth
- Revenue contribution by Sales Channel
- Geographic revenue distribution

### Key Insights

- Revenue reached **$19.96M**, representing **46.5% growth versus the comparable prior-year period**.
- Gross Profit reached approximately **$3.40M**, while Gross Margin improved to **17.05%** from **9.59%** in the comparison period.
- Sales Representative is the larger revenue channel, contributing approximately **58.5% of total revenue**, compared with **41.5% Online**.
- The **United States** is the largest geographic contributor, generating approximately **$9.55M** in revenue.
- Revenue shows a clear upward trajectory across the available years, with the latest period continuing that broader growth pattern.
- The page is filter-driven; KPI and chart results change according to the selected **Year** and **Sales Channel**, so insights should be interpreted within the active filter context.

---

## 2 — Profitability Investigation

![Profitability Investigation](./images/02.png)

This page was created after identifying a profitability anomaly in the Sales Representative channel. Its purpose is to move beyond descriptive reporting and investigate **where the negative margin occurs and why**.

### What this page shows

- Gross Margin % trend by month
- Gross Profit by Category and Subcategory
- Average Unit Price versus Average Estimated Unit Cost
- Cost vs Price Gap
- Revenue contribution by product subcategory
- Key Influencers analysis
- Detailed profitability by category, subcategory, and year

### Key Insights

- Negative profitability is concentrated in the **Sales Representative** channel.
- The largest losses occur within **Bikes**, particularly **Road Bikes** and **Touring Bikes**.
- Road Bikes and Touring Bikes show persistently negative margins in the Sales Representative context.
- The analysis indicates that the issue is **not primarily caused by discounts**.
- The deeper investigation shows that the base selling price can be **below the Estimated Unit Cost even before discounts**, providing a direct explanation for the negative gross margin.
- Mountain Bikes remain profitable within the Bikes category, showing that the issue is concentrated rather than affecting the entire category.
- Clothing subcategories such as Caps and Jerseys also contain negative-margin items, but their financial impact is substantially smaller than the Bikes losses.

### Investigation Path

```text
Sales Representative
        ↓
Negative Gross Margin
        ↓
Bikes
        ↓
Road Bikes + Touring Bikes
        ↓
Selling Price < Estimated Unit Cost
        ↓
Margin Erosion before Discount
```

---

## 3 — Channel Performance

![Channel Performance](./images/03.png)

This page compares the two sales channels to understand how their revenue contribution and profitability differ.

### What this page shows

- Quarterly Gross Profit by Sales Channel
- Revenue trends by Year, Quarter, and Channel
- Revenue contribution by Category and Channel
- Category profitability by Sales Channel
- Dynamic channel comparison findings

### Key Insights

- Sales Representative generates approximately **2.7× the revenue of Online** across the analyzed period.
- Despite its larger revenue contribution, the Sales Representative channel has a **negative overall gross margin** in the investigated context.
- Online maintains a substantially stronger margin, at approximately **41%** in the displayed comparison.
- The profitability gap is largely explained by losses concentrated in **Bikes**, especially Road Bikes and Touring Bikes within Sales Representative sales.
- Sales Representative is the channel associated with **Components sales**, while Online contributes across the other displayed categories.
- The revenue gap between the two channels has been **narrowing in the more recent periods**, making channel mix an important area for continued monitoring.

---

## Data Source

The project uses **AdventureWorks2025**, Microsoft's sample **OLTP** database for SQL Server.

AdventureWorks is a widely used sample database for learning and demonstrating SQL Server, data modeling, and analytical solutions. The 2025 OLTP backup was restored locally and used as the transactional source for this project.

**Official Microsoft source:**  
https://learn.microsoft.com/en-us/sql/samples/adventureworks-install-configure


---

## Author

**Salman Al-Jbae**  
Data Analysis | Management Information Systems Student

**Email:** salmansss113@gmail.com

---

## Closing Note

This project represents more than a Power BI dashboard: it demonstrates an **End-to-End analytical workflow**, starting from a transactional SQL database and progressing through **Denormalization, Data Modeling, Time Intelligence, visualization, investigation, and root cause analysis**.

> **The goal is not simply to show what happened — but to understand why it happened.**
