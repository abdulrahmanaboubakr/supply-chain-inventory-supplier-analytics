# SQL analysis

`SupplyChainAnalysis.sql` (SQL Server / T-SQL) analyzes the supply chain data.

## Setup
1. Create a database named `SupplyChain`.
2. Import the 7 CSV files from `data/` as tables with the same names.
3. Run the script from the top.

## Contents
1. **Data quality checks:** row counts, duplicate keys, and business-rule checks (prices, dates, defects, sales reconciliation).
2. **Inventory performance:** latest inventory value, reorder status by warehouse, days on hand (DOH) status, and the view `vw_InventoryPerformance`.
3. **Inventory turnover:** view `vw_InventoryTurnover`.
4. **ABC analysis:** view `vw_ProductABC`.
5. **Stockout performance:** view `vw_StockoutPerformance`.
6. **Supplier performance:** view `vw_SupplierPerformance` (on-time delivery, lead time, defect rate).
