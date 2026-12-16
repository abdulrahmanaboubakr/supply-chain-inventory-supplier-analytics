# Power BI : Inventory & Supplier Performance

## 1- Adding Date Table
```DAX
Calendar = 
ADDCOLUMNS(
    CALENDAR(
        DATE(2025, 1, 1),
        DATE(2026, 11, 30)
    ),
    "Year", YEAR([Date]),
    "Month Number", MONTH([Date]),
    "Month", FORMAT([Date], "MMM"),
    "Year-Month", FORMAT([Date], "YYYY-MM"),
    "WeekStart", [Date] - WEEKDAY([Date], 2) + 1,
    "Quarter", "Q" & FORMAT([Date], "Q")
)
```
## 2. Modeling
All one-to-many, single direction, "one" side on the left.

| From (one) | To (many) |
|---|---|
| Products[product_id] | Sales, InventorySnapshots, PurchaseOrders |
| Suppliers[supplier_id] | PurchaseOrders |
| Warehouses[warehouse_id] | Sales, InventorySnapshots, PurchaseOrders |
| PurchaseOrders[po_id] | Shipments |
| Calender[Date] | Sales[date], InventorySnapshots[snapshot_date], PurchaseOrders[order_date] |


## Columns Created
**Sales**
```DAX
COGS = Sales[units_sold] * RELATED(Products[unit_cost])
```
**PurchaseOrders**
```DAX
Final Delivery = CALCULATE(MAX(Shipments[delivery_date])) ### There are more than one shipment for each purchase order So, I should get the last shipment delivery date
Lead Time Days = IF(PurchaseOrders[status] = "Received", DATEDIFF(PurchaseOrders[order_date], PurchaseOrders[Final Delivery], DAY))
On Time Flag = IF(PurchaseOrders[status] = "Received", IF(PurchaseOrders[Final Delivery] <= PurchaseOrders[promised_date], 1, 0))
```
Only fully received POs count for lead time and on-time delivery.

## 4. Measures (create a table called `Measures` for tidiness)

### Inventory
```DAX
Inventory Value =
VAR d = MAX(InventorySnapshots[snapshot_date])
RETURN CALCULATE(SUM(InventorySnapshots[inventory_value]), InventorySnapshots[snapshot_date] = d)

On Hand Units =
VAR d = MAX(InventorySnapshots[snapshot_date])
RETURN CALCULATE(SUM(InventorySnapshots[on_hand_qty]), InventorySnapshots[snapshot_date] = d)

On Order Units =
VAR d = MAX(InventorySnapshots[snapshot_date])
RETURN CALCULATE(SUM(InventorySnapshots[on_order_qty]), InventorySnapshots[snapshot_date] = d)

Avg Inventory Value =
AVERAGEX(
    VALUES(InventorySnapshots[snapshot_date]),
    CALCULATE(SUM(InventorySnapshots[inventory_value]))
)

COGS = SUM(Sales[COGS])
Revenue = SUM(Sales[revenue])
Units Sold = SUM(Sales[units_sold])
Units Demanded = SUM(Sales[units_demanded])

Days In Period = DATEDIFF(MIN(Date[Date]), MAX(Date[Date]), DAY) + 1

Inventory Turnover = DIVIDE([COGS], [Avg Inventory Value]) * DIVIDE(365, [Days In Period])

Days of Inventory On Hand = DIVIDE(365, [Inventory Turnover])

Stockout Rate = DIVIDE(SUM(Sales[units_lost]), [Units Demanded])

Stockout Snapshot % =
DIVIDE(
    CALCULATE(COUNTROWS(InventorySnapshots), InventorySnapshots[on_hand_qty] = 0),
    COUNTROWS(InventorySnapshots)
)

Avg Daily Demand 30d =
DIVIDE(
    CALCULATE(SUM(Sales[units_demanded]), DATESINPERIOD(Date[Date], MAX(Date[Date]), -30, DAY)),
    30
)

Days of Cover = DIVIDE([On Hand Units], [Avg Daily Demand 90d])

Excess Inventory Value =
SUMX(
    VALUES(Products[product_id]),
    VAR need = [Avg Daily Demand 90d] * 30 * MAX(Products[unit_cost])
    RETURN MAX(0, [Inventory Value] - need)
)

Excess % = DIVIDE([Excess Inventory Value], [Inventory Value])
```
Excess means stock above 30 days of demand. Change the 30 if you want another threshold, or make it a What-if parameter so viewers can move it.

### ABC classification
```DAX
ABC Class =
VAR cur = [COGS]
VAR tot = CALCULATE([COGS], ALLSELECTED(Products))
VAR before = SUMX(FILTER(ALLSELECTED(Products), [COGS] > cur), [COGS])
VAR pct = DIVIDE(before, tot)
RETURN IF(ISBLANK(cur), BLANK(), IF(pct < 0.8, "A", IF(pct < 0.95, "B", "C")))
```
Use it in a product table. Because it's a measure it can't go on a slicer or axis; if you need that, build a calculated table or compute the class in Power Query.

### Supplier performance
```DAX
Avg Lead Time = AVERAGE(PurchaseOrders[Lead Time Days])

On-Time Delivery % = DIVIDE(SUM(PurchaseOrders[On Time Flag]), COUNT(PurchaseOrders[On Time Flag]))

Defect Rate = DIVIDE(SUM(Shipments[defective_qty]), SUM(Shipments[received_qty]))

Lead Time Variability = STDEV.P(PurchaseOrders[Lead Time Days])

Reliability Score =
VAR otd = [On-Time Delivery %]
VAR quality = 1 - MIN(1, DIVIDE([Defect Rate], 0.05))
VAR consistency = 1 - MIN(1, DIVIDE([Lead Time Variability], [Avg Lead Time]))
RETURN 100 * (0.5 * otd + 0.3 * quality + 0.2 * consistency)
```
Weights are 50% on-time, 30% quality, 20% consistency, with 5% defects scoring zero on quality. State these in the dashboard; they are your design choice.

### Product analysis
```DAX
Demand CV =
VAR t = ADDCOLUMNS(VALUES(Date[WeekStart]), "@u", CALCULATE(SUM(Sales[units_demanded])))
RETURN DIVIDE(STDEVX.P(t, [@u]), AVERAGEX(t, [@u]))

Slow Moving Flag = IF([Days of Cover] > 120, "Slow-moving", "OK")

Replenish Flag = IF([Days of Cover] < [Avg Lead Time], 1, 0)
```
Replenishment priority = Replenish Flag = 1, sorted by ABC class (A first), then lowest Days of Cover.


