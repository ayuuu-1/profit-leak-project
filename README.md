# Profit Leak Finder: Where Is an Online Store Losing Money?

**R$13.2M in sales turns into only R$2.3M of true profit, an 18% margin after refunds.**
This project builds a true-profit model on top of an e-commerce marketplace dataset, then finds the categories and sellers that look good on sales but lose money after costs.

**Tools:** MySQL (cleaning, joins, profit logic) | Power BI (3-page dashboard, what-if analysis)

---

## 1. The business problem

Online sellers often track revenue and assume high sales mean healthy business. But returns, shipping, marketplace fees, ad spend and product cost all reduce what is actually kept. This project answers one question:

> **Which categories and sellers look profitable on revenue but lose money after costs?**

## 2. Data

Public **Olist Brazilian E-Commerce** dataset (Kaggle): about 100K orders from 2016 to 2018 across 9 linked tables.

*Data credit: Olist Brazilian E-Commerce Public Dataset (Kaggle), used here for educational and portfolio purposes. Check the dataset page for its licence terms.*

| Table | Rows | Used for |
|---|---|---|
| order_items | 112,650 | Main fact table (price, freight per item) |
| orders | 99,441 | Order status and dates |
| products | 32,951 | Category |
| category_translation | 71 | Portuguese to English category names |
| sellers | 3,095 | Seller state |
| reviews | 99,222 loaded | Customer satisfaction (return-risk proxy) |
| order_payments, customers | | Loaded and checked, not joined into the profit table |

**Important: what is real data and what is assumed**

| Real (from the dataset) | Modeled (my assumptions) |
|---|---|
| Item price | Product cost (COGS) |
| Freight value | Marketplace fee |
| Order status | Advertising spend |
| Review scores | Refund and return rates |
| Order dates, seller location | Share of freight the seller absorbs |

Olist has no cost, ad or returns data, so those were added as clearly labeled assumptions (section 4). Every assumption lives in its own table and can be replaced with a client's real figures.

## 3. Method

1. **Loaded** 8 tables into MySQL and checked row counts against the source files.
2. **Data quality checks** (duplicates, orphan keys, bad prices, status mix, missing categories). Findings are in section 7.
3. **Built a one-row-per-order-item base table** (`base_items`) by joining orders, products, translations, sellers and a summarized reviews table. Control check: **112,650 rows and R$13,591,644 total price**, identical to the source, which proves no join duplicated or dropped sales.
4. **Added cost assumptions** in two tables (`assumptions`, `category_assumptions`).
5. **Built a profit view** (`profit_items`, `profit_final`) on **delivered orders only** (110,197 items).
6. **Validated** by recalculating individual items by hand and reconciling the cost waterfall to total cost.
7. **Dashboard** in Power BI, with totals reconciled to the SQL results.

**Key modeling decision:** payments and reviews can have several rows per order. Joining them directly would duplicate item revenue, so reviews were first reduced to one row per order (worst score kept), and payments were left out of the join.

## 4. Profit logic and assumptions

```
Refund proxy     = price x 30%            (only if review score is 1 or 2)
Net revenue      = price - refund proxy
COGS             = price x category COGS % (default 55%; 70% for electronics-type
                   categories; 40% for beauty/fashion/gifts-type categories)
Marketplace fee  = price x 12%
Ad spend         = price x 6%
Freight absorbed = freight x 40%
Return handling  = freight x 30%          (only if review score is 1 or 2)

True profit = net revenue - COGS - fee - ads - freight absorbed - return handling
```

Olist has no returns table, so **low review scores (1 to 2 stars) are used as a proxy for return risk**. This is a simplification and the weakest assumption in the model.

## 5. Key findings

**Overall (delivered orders, 110,197 items)**

| | R$ | Share of gross |
|---|---|---|
| Gross revenue | 13,221,498 | 100% |
| Refunds (proxy) | 590,616 | 4.5% |
| COGS | 6,979,742 | 52.8% |
| Marketplace fees | 1,586,691 | 12.0% |
| Ads | 793,153 | 6.0% |
| Freight absorbed | 879,316 | 6.7% |
| Return handling | 102,372 | 0.8% |
| **True profit** | **2,289,607** | **17.3%** (18.1% of net revenue) |

**Category leaks.** Under the assumed 70% COGS, several electronics-type categories earn almost nothing or lose money despite large revenue:

| Category | Revenue (R$) | True profit (R$) | True margin |
|---|---|---|---|
| computers_accessories | 888,725 | -5,464 | -0.6% |
| telephony | 309,860 | -8,559 | -2.9% |
| electronics | 155,044 | -8,444 | -5.7% (the lowest of the larger categories) |
| watches_gifts | 1,166,177 | 399,351 | 35.7% |
| health_beauty | 1,233,132 | 397,036 | 33.3% |
| bed_bath_table | 1,023,435 | 129,301 | 13.4% (high revenue, thin margin) |

fixed_telephony also loses about R$4,740. Four categories with real sales volume (telephony, electronics, computers_accessories, fixed_telephony) lose money. A fifth, home_comfort_2, loses only R$13 on 30 items.

**Seller leaks.** Among 462 sellers with 50 or more items sold, **54 (about 12%) lose money**. They differ from profitable sellers in a clear way:

| | Profitable sellers (408) | Loss-making sellers (54) |
|---|---|---|
| Average price per item | R$117.0 | **R$49.7** |
| Freight as % of price | 16.8% | **32.2%** |
| Low-review rate | 13.9% | **19.7%** |

The 15 least profitable sellers (50+ items) together lose about **R$29.9K** on about R$204.9K of revenue. This is a real pattern, but small next to total profit (about 1.3%), so category economics matter more than individual sellers.

**Price bands.** The same pattern shows up item by item. Freight takes a far larger share of cheap items, and their modeled margin turns negative:

| Item price | Freight as % of price (real data) | True margin (modeled) |
|---|---|---|
| R$200+ | 7.7% | 22.6% |
| R$100-200 | 16.1% | 18.7% |
| R$50-100 | 23.9% | 14.5% |
| R$25-50 | 39.7% | 6.2% |
| Under R$25 | 77.3% | -15.7% |

The freight column comes straight from the data. The margin column depends on the assumption that sellers absorb 40% of freight.

**Sensitivity.** COGS is the biggest cost (52.8% of revenue). In the dashboard's what-if slider, a 10% change in COGS moves true profit by about R$0.7M, from roughly R$2.3M to R$3.0M or R$1.6M.

## 6. Recommendations

1. **Set a minimum order value or bundle low-priced items** for sellers averaging under about R$50 per item, where freight is a third of the price.
2. **Review freight policy** (free-shipping thresholds, shipping fees) on items where freight exceeds 30% of price.
3. **Pause ads and discounts** on loss-making sellers and on thin-margin electronics categories until unit economics are fixed.
4. **Follow up on high-complaint sellers** (several of the worst have 30% or more low reviews).
5. **Replace the assumptions with real costs.** The pattern (cheap items, heavy freight, thin electronics margins) comes from the data, but the exact size of each leak depends on actual COGS, fees and ad spend.

## 7. Data quality log (summary)

| Issue | Impact | Action |
|---|---|---|
| 610 products have no category (1,603 items) | Blank categories | Labeled "unknown", kept |
| 2 review rows missing after import (99,222 vs 99,224) | Negligible, reviews used only as a flag | Documented |
| 814 review rows share a review_id; some orders have several reviews | Joining directly would inflate revenue | Reduced to one row per order |
| 2,961 orders have multiple payment rows | Joining would duplicate revenue | Payments not joined |
| 944 items have no review | No satisfaction signal | Kept as NULL, not filled |
| About 3% of orders are not delivered | Would overstate revenue | Profit calculated on delivered orders only |
| Hidden carriage-return character at the end of the last column of some CSVs | Category names failed to match in joins and filters | Removed with REPLACE, tables rebuilt |
| No duplicate items, orphan keys or zero/negative prices | | Verified: none |

## 8. Dashboard

| Page | What it shows |
|---|---|
| **Overview** | Revenue vs true profit KPIs, monthly trend (2017 to 2018) and the loss-making categories |
| **Leak Finder** | Scatter of revenue vs true margin by category, the 15 least profitable sellers, and margin vs freight by item price |
| **Margin Waterfall** | Gross revenue down to true profit, with a COGS what-if slider |

![Overview](docs/page1_overview.png)
![Leak Finder](docs/page2_leak_finder.png)
![Margin Waterfall](docs/page3_waterfall.png)

## 9. Validation

- Base table totals match the source: 112,650 items, R$13,591,644 price.
- Delivered-order view: 110,197 items, R$13,221,498 revenue.
- Individual items recalculated by hand matched the SQL view.
- Cost waterfall components sum to total cost (R$10,341,274).
- Power BI totals match the SQL totals.

## 10. Limitations

- Costs, fees, ads and refund rates are modeled, not observed.
- Low review score is only a proxy for returns.
- Data covers 2016 to 2018 in one country; 2016 volume is very small.
- Category COGS levels are illustrative and drive the category results, so the category ranking should be treated as a scenario, not a measurement.

## 11. Repository structure

```
profit-leak-project/
  README.md
  sql/profit_leak_project.sql
  cleaned_data/profit_final.csv
  dashboard/profit_leak_dashboard.pbix
  docs/data_quality_log.txt
  docs/page1_overview.png, page2_leak_finder.png, page3_waterfall.png
  docs/profit_leak_dashboard.pdf
```

Raw Olist files are not included. Download them from Kaggle: "Brazilian E-Commerce Public Dataset by Olist".

---
**Author:** Ayush Mishra | mishrajayush@gmail.com
