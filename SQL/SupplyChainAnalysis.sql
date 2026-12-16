use SupplyChain;
Go

-- Check number of records for each table:
SELECT 'Products' AS TableName, COUNT(*) AS TotalRows FROM Products
UNION ALL
SELECT 'Suppliers', COUNT(*) FROM Suppliers
UNION ALL
SELECT 'Warehouses', COUNT(*) FROM Warehouses
UNION ALL
SELECT 'PurchaseOrders', COUNT(*) FROM PurchaseOrders
UNION ALL
SELECT 'Shipments', COUNT(*) FROM Shipments
UNION ALL
SELECT 'InventorySnapshots', COUNT(*) FROM InventorySnapshots
UNION ALL
SELECT 'Sales', COUNT(*) FROM Sales;

-- Check if there is any duplicated rows
select product_id, COUNT(*) from Products group by product_id Having COUNT(*) > 1 ;
select supplier_id, COUNT(*) from Suppliers group by supplier_id Having COUNT(*) > 1 ;
select warehouse_id, COUNT(*) from Warehouses group by warehouse_id Having COUNT(*) > 1 ;
select sale_id, COUNT(*) from Sales group by sale_id Having COUNT(*) > 1 ;
select shipment_id, COUNT(*) from Shipments group by shipment_id Having COUNT(*) > 1 ;
select po_id, COUNT(*) from PurchaseOrders group by po_id Having COUNT(*) > 1 ;

-- Check business cases data consistency
-- 1- check if there is a product has price lower than cost, zero or negative
select * from Products where unit_price < unit_cost or unit_price < 0 or unit_price = 0;
-- 2 check if promise data in purchase order is before order 
select * from PurchaseOrders where promised_date < order_date;
-- 3 check if defect quantity is more than recieved
select * from Shipments where defective_qty > received_qty OR defective_qty < 0 OR received_qty < 0;
-- 4  check whether the sales quantities reconcile with demand. 
select * from Sales where units_sold + units_lost <> units_demanded OR units_sold < 0 OR units_lost < 0;



-- Inventory Performance Analysis
-- 1) Calculate Inventory based on latest date
WITH LatestSnap AS
(
    SELECT MAX(snapshot_date) AS latestDate
    FROM InventorySnapshots
)
SELECT
    ih.snapshot_date,
    ih.warehouse_id,
    SUM(ih.inventory_value) AS TotalInventory
FROM InventorySnapshots ih
JOIN LatestSnap ls
    ON ih.snapshot_date = ls.latestDate
GROUP BY
    ih.snapshot_date,
    ih.warehouse_id;
-- Check by products 
SELECT
    i.snapshot_date,
    i.warehouse_id,
    i.product_id,
    p.product_name,
    SUM(inventory_value) AS TotalInventory
FROM InventorySnapshots i join Products p on i.product_id = p.product_id
WHERE snapshot_date = (
    SELECT MAX(snapshot_date)
    FROM InventorySnapshots
)
GROUP BY
    i.snapshot_date,
    i.warehouse_id,
    i.product_id,
    p.product_name
ORDER BY TotalInventory DESC;

-- Check which products needs a replenishment and in which warehouse ( ROP 50 %,30%,20%)
with warehoueseROP As (
SELECT
    i.snapshot_date,
    i.warehouse_id,
    i.product_id,
    p.product_name,
    i.on_hand_qty,
    case
        when warehouse_id = 'WH01' Then p.reorder_point_units * 0.5
        when warehouse_id = 'WH02' then p.reorder_point_units * 0.3
        when warehouse_id = 'WH03' Then p.reorder_point_units  * 0.2
    End AS WarehouseReorder,
    case
        when warehouse_id = 'WH01' Then p.safety_stock_units * 0.5
        when warehouse_id = 'WH02' then p.safety_stock_units * 0.3
        when warehouse_id = 'WH03' Then p.safety_stock_units  * 0.2
    End AS warehousesafteystock
FROM InventorySnapshots i join Products p on i.product_id = p.product_id
WHERE snapshot_date = (
    SELECT MAX(snapshot_date)

    FROM InventorySnapshots
)
)
select
    snapshot_date,
    warehouse_id,
    product_id,
    product_name,
    on_hand_qty,
    WarehouseReorder,
    warehousesafteystock,
    case
        when WarehouseReorder > on_hand_qty Then 'Replenishment Required.'
        Else 'Above Reorder Point.'
    End As Inventory_Status,
    case
        when on_hand_qty - warehousesafteystock > 0 Then 'Potential Transferable Stock.'
        Else 'No Transferable Stock.'
    End As Available_Inventory
from warehoueseROP


-- Get sales for each product and warehouse for last 30 days
select
s.product_id,
p.product_name,
s.warehouse_id,
sum(s.units_demanded) as total_demand,
SUM(s.units_demanded) / 30.0 AS AverageDailyDemand
from Sales s join Products p on s.product_id = p.product_id
where s.date >= DATEADD(Day,-29,(select MAX(date) from Sales))
group by 
s.product_id,
s.warehouse_id,
p.product_name
order by total_demand desc;


-- Calculate DOH based on Lates on-hd-qty
with AvgDemand As (
select
s.product_id,
p.product_name,
s.warehouse_id,
sum (s.units_demanded) As totalDemand,
SUM(s.units_demanded) / 30.0 AS AverageDailyDemand
from Sales s join Products p on s.product_id = p.product_id
where s.date >= DATEADD(Day,-29,(select MAX(date) from Sales))
group by 
s.product_id,
s.warehouse_id,
p.product_name
)
select 
ad.product_id,
ad.product_name,
ad.warehouse_id,
ad.AverageDailyDemand,
ad.totalDemand,
ih.on_hand_qty,
ih.on_hand_qty / ad.AverageDailyDemand As DOH,
case
    when ih.on_hand_qty / ad.AverageDailyDemand < 7 then 'Critical'
    when ih.on_hand_qty / ad.AverageDailyDemand <= 14 Then 'Low'
    when ih.on_hand_qty / ad.AverageDailyDemand <=30 then 'Healthy'
    Else 'Excess'
End As DOHStatus
from InventorySnapshots ih join AvgDemand ad on ih.product_id = ad.product_id AND ih.warehouse_id = ad.warehouse_id
where snapshot_date = (select max (snapshot_date) from InventorySnapshots)
order by DOH desc;

-- DOH Status count values
with AvgDemand As (
select
s.product_id,
s.warehouse_id,
sum (s.units_demanded) As totalDemand,
SUM(s.units_demanded) / 30.0 AS AverageDailyDemand
from Sales s
where s.date >= DATEADD(Day,-29,(select MAX(date) from Sales))
group by 
s.product_id,
s.warehouse_id
),
InventoryDOH AS
(
    SELECT
        ih.product_id,
        ih.warehouse_id,
        CAST(ih.on_hand_qty AS DECIMAL(18,2))
            / NULLIF(ad.AverageDailyDemand, 0) AS DOH,
        CASE
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) < 7
                THEN 'Critical'
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) <= 14
                THEN 'Low'
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) <= 30
                THEN 'Healthy'
            ELSE 'Excess'
        END AS DOHStatus
    FROM InventorySnapshots ih
    JOIN AvgDemand ad
        ON ih.product_id = ad.product_id
        AND ih.warehouse_id = ad.warehouse_id
    WHERE ih.snapshot_date = (
        SELECT MAX(snapshot_date) FROM InventorySnapshots
    )
)
SELECT
    DOHStatus,
    COUNT(*) AS NumberOfProducts
FROM InventoryDOH
GROUP BY DOHStatus
ORDER BY NumberOfProducts DESC;

-- Products with critical and less than reorder point
with warehoueseROP As (
SELECT
    i.snapshot_date,
    i.warehouse_id,
    i.product_id,
    p.product_name,
    i.on_hand_qty,
    case
        when warehouse_id = 'WH01' Then p.reorder_point_units * 0.5
        when warehouse_id = 'WH02' then p.reorder_point_units * 0.3
        when warehouse_id = 'WH03' Then p.reorder_point_units  * 0.2
    End AS WarehouseReorder
FROM InventorySnapshots i join Products p on i.product_id = p.product_id
WHERE snapshot_date = (
    SELECT MAX(snapshot_date) FROM InventorySnapshots)),
AvgDemand As (
select
s.product_id,
s.warehouse_id,
sum (s.units_demanded) As totalDemand,
SUM(s.units_demanded) / 30.0 AS AverageDailyDemand
from Sales s
where s.date >= DATEADD(Day,-29,(select MAX(date) from Sales))
group by 
s.product_id,
s.warehouse_id
),
InventoryDOH AS
(
    SELECT
        ih.product_id,
        ih.warehouse_id,
        CAST(ih.on_hand_qty AS DECIMAL(18,2))
            / NULLIF(ad.AverageDailyDemand, 0) AS DOH,
        CASE
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) < 7
                THEN 'Critical'
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) <= 14
                THEN 'Low'
            WHEN ih.on_hand_qty / NULLIF(ad.AverageDailyDemand, 0) <= 30
                THEN 'Healthy'
            ELSE 'Excess'
        END AS DOHStatus
    FROM InventorySnapshots ih
    JOIN AvgDemand ad
        ON ih.product_id = ad.product_id
        AND ih.warehouse_id = ad.warehouse_id
    WHERE ih.snapshot_date = (
        SELECT MAX(snapshot_date) FROM InventorySnapshots
    )
)
select wp.product_id, wp.product_name, wp.warehouse_id,wp.on_hand_qty,wp.WarehouseReorder,id.DOH,id.DOHStatus from warehoueseROP wp 
join InventoryDOH id on wp.product_id = id.product_id and wp.warehouse_id = id.warehouse_id
where id.DOHStatus = 'Critical' And wp.on_hand_qty < WarehouseReorder;



-- Inventory Perfromance KPIs

CREATE OR ALTER VIEW dbo.vw_InventoryPerformance
AS

WITH LatestSnapshot AS
(
    SELECT MAX(snapshot_date) AS LatestDate
    FROM InventorySnapshots
),

AvgDemand AS
(
    SELECT
        s.product_id,
        s.warehouse_id,
        SUM(s.units_demanded) AS TotalDemand,
        SUM(s.units_demanded) / 30.0 AS AverageDailyDemand
    FROM Sales s
    WHERE s.date >= DATEADD(
        DAY, -29,
        (SELECT MAX(date) FROM Sales)
    )
    GROUP BY
        s.product_id,
        s.warehouse_id
),

InventoryBase AS
(
    SELECT
        i.snapshot_date,
        i.product_id,
        p.product_name,
        i.warehouse_id,

        i.on_hand_qty,
        i.on_order_qty,

        CAST(i.inventory_value AS DECIMAL(18,2))
            AS InventoryValue,

        CAST(
            CASE
                WHEN i.warehouse_id = 'WH01'
                    THEN p.reorder_point_units * 0.50
                WHEN i.warehouse_id = 'WH02'
                    THEN p.reorder_point_units * 0.30
                WHEN i.warehouse_id = 'WH03'
                    THEN p.reorder_point_units * 0.20
                ELSE 0
            END AS DECIMAL(18,2)
        ) AS WarehouseROP,

        CAST(
            CASE
                WHEN i.warehouse_id = 'WH01'
                    THEN p.safety_stock_units * 0.50
                WHEN i.warehouse_id = 'WH02'
                    THEN p.safety_stock_units * 0.30
                WHEN i.warehouse_id = 'WH03'
                    THEN p.safety_stock_units * 0.20
                ELSE 0
            END AS DECIMAL(18,2)
        ) AS WarehouseSafetyStock,

        ad.TotalDemand,
        ad.AverageDailyDemand

    FROM InventorySnapshots i
    JOIN Products p
        ON i.product_id = p.product_id

    LEFT JOIN AvgDemand ad
        ON i.product_id = ad.product_id
        AND i.warehouse_id = ad.warehouse_id

    WHERE i.snapshot_date = (
        SELECT LatestDate FROM LatestSnapshot
    )
),

InventoryMetrics AS
(
    SELECT
        *,
        CAST(on_hand_qty AS DECIMAL(18,2))
            / NULLIF(AverageDailyDemand, 0) AS DOH,

        CASE
            WHEN on_hand_qty < WarehouseSafetyStock
                THEN 'Below Safety Stock'
            WHEN on_hand_qty < WarehouseROP
                THEN 'Below Reorder Point'
            ELSE 'Above Reorder Point'
        END AS ReplenishmentStatus,

        CASE
            WHEN WarehouseROP > on_hand_qty
                THEN WarehouseROP - on_hand_qty
            ELSE 0
        END AS ReplenishmentGap

    FROM InventoryBase
)

SELECT
    snapshot_date,
    product_id,
    product_name,
    warehouse_id,
    on_hand_qty,
    on_order_qty,
    InventoryValue,
    TotalDemand,
    AverageDailyDemand,
    WarehouseROP,
    WarehouseSafetyStock,
    DOH,
    ReplenishmentGap,
    ReplenishmentStatus,

    CASE
        WHEN AverageDailyDemand IS NULL
            OR AverageDailyDemand = 0
            THEN 'No Recent Demand'
        WHEN DOH < 7 THEN 'Critical'
        WHEN DOH <= 14 THEN 'Low'
        WHEN DOH <= 30 THEN 'Healthy'
        ELSE 'Excess'
    END AS DOHStatus

FROM InventoryMetrics;


SELECT
    SUM(InventoryValue) AS TotalInventoryValue,
    SUM(on_hand_qty) AS TotalOnHandUnits,
    SUM(on_order_qty) AS TotalOnOrderUnits,
    SUM(ReplenishmentGap) AS TotalReplenishmentGap,
    COUNT(*) AS ProductWarehouseCombinations
FROM dbo.vw_InventoryPerformance;

SELECT
    DOHStatus,
    COUNT(*) AS ProductWarehouseCount,
    SUM(InventoryValue) AS InventoryValue
FROM dbo.vw_InventoryPerformance
GROUP BY DOHStatus
ORDER BY ProductWarehouseCount DESC;

-- Product Turnover

CREATE OR ALTER VIEW dbo.vw_InventoryTurnover
AS
WITH SalesCOGS AS
(
    SELECT
        s.product_id,
        s.warehouse_id,
        SUM(
            CAST(s.units_sold AS DECIMAL(18,2))
            * p.unit_cost
        ) AS TotalCOGS
    FROM Sales s
    JOIN Products p
        ON s.product_id = p.product_id
    GROUP BY s.product_id, s.warehouse_id
),
AverageInventory AS
(
    SELECT
        product_id,
        warehouse_id,
        AVG(CAST(inventory_value AS DECIMAL(18,2)))
            AS AverageInventoryValue
    FROM InventorySnapshots
    GROUP BY product_id, warehouse_id
),
Period AS
(
    SELECT
        DATEDIFF(
            DAY,
            MIN(date),
            MAX(date)
        ) + 1 AS PeriodDays
    FROM Sales
)
SELECT
    c.product_id,
    p.product_name,
    c.warehouse_id,
    c.TotalCOGS,
    a.AverageInventoryValue,
    d.PeriodDays,

    c.TotalCOGS * 365.0 / NULLIF(d.PeriodDays, 0)
        AS AnnualizedCOGS,

    (c.TotalCOGS * 365.0 / NULLIF(d.PeriodDays, 0))
        / NULLIF(a.AverageInventoryValue, 0)
        AS InventoryTurnover

FROM SalesCOGS c
JOIN AverageInventory a
    ON c.product_id = a.product_id
    AND c.warehouse_id = a.warehouse_id
JOIN Products p
    ON c.product_id = p.product_id
CROSS JOIN Period d;

-- ABC Analysis

CREATE OR ALTER VIEW dbo.vw_ProductABC
AS
WITH ProductConsumption AS
(
    SELECT
        p.product_id,
        p.product_name,
        p.category,
        SUM(s.units_demanded) AS TotalDemand,

        SUM(
            CAST(s.units_demanded AS DECIMAL(18,2))
            * p.unit_cost
        ) AS ConsumptionValue

    FROM Products p
    JOIN Sales s
        ON p.product_id = s.product_id
    GROUP BY
        p.product_id,
        p.product_name,
        p.category
)
,
CumulativeConsumption AS
(
    SELECT
        *,
        SUM(ConsumptionValue) OVER () AS TotalConsumptionValue,

        SUM(ConsumptionValue) OVER (
            ORDER BY ConsumptionValue DESC, product_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS CumulativeValue

    FROM ProductConsumption
)
SELECT
    product_id,
    product_name,
    category,
    TotalDemand,
    ConsumptionValue,

    CumulativeValue
        / NULLIF(TotalConsumptionValue, 0)
        AS CumulativePercentage,

    CASE
        WHEN (CumulativeValue - ConsumptionValue)
             / NULLIF(TotalConsumptionValue, 0) < 0.80
            THEN 'A'

        WHEN (CumulativeValue - ConsumptionValue)
             / NULLIF(TotalConsumptionValue, 0) < 0.95
            THEN 'B'

        ELSE 'C'
    END AS ABC_Class

FROM CumulativeConsumption;

-- Create Stock out 
CREATE OR ALTER VIEW dbo.vw_StockoutPerformance
AS
SELECT
    DATEFROMPARTS(
        YEAR(s.date),
        MONTH(s.date),
        1
    ) AS SalesMonth,

    s.product_id,
    p.product_name,
    s.warehouse_id,

    SUM(s.units_demanded) AS TotalDemand,
    SUM(s.units_sold) AS UnitsSold,
    SUM(s.units_lost) AS LostSalesUnits,

    SUM(
        CAST(s.units_lost AS DECIMAL(18,2))
        * p.unit_price
    ) AS EstimatedLostSalesValue

FROM Sales s
JOIN Products p
    ON s.product_id = p.product_id

GROUP BY
    DATEFROMPARTS(
        YEAR(s.date),
        MONTH(s.date),
        1
    ),
    s.product_id,
    p.product_name,
    s.warehouse_id;


-- Inventory turnover
SELECT TOP 10 *
FROM dbo.vw_InventoryTurnover
ORDER BY InventoryTurnover DESC;

-- ABC distribution
SELECT
    ABC_Class,
    COUNT(*) AS ProductCount,
    SUM(ConsumptionValue) AS ConsumptionValue
FROM dbo.vw_ProductABC
GROUP BY ABC_Class;

-- Stockout performance
SELECT
    SUM(TotalDemand) AS TotalDemand,
    SUM(UnitsSold) AS UnitsSold,
    SUM(LostSalesUnits) AS LostSales,
    SUM(LostSalesUnits) * 100.0
        / NULLIF(SUM(TotalDemand), 0) AS StockoutRate
FROM dbo.vw_StockoutPerformance;


-- Supplier Performance
CREATE OR ALTER VIEW dbo.vw_SupplierPerformance
AS

WITH ShipmentSummary AS
(
    SELECT
        po_id,
        SUM(received_qty) AS TotalReceivedQty,
        SUM(defective_qty) AS TotalDefectiveQty,
        MAX(delivery_date) AS FinalDeliveryDate
    FROM Shipments
    GROUP BY po_id
),

PurchaseOrderPerformance AS
(
    SELECT
        po.po_id,
        po.supplier_id,
        po.order_date,
        po.promised_date,
        po.ordered_qty,

        COALESCE(ss.TotalReceivedQty, 0)
            AS TotalReceivedQty,

        COALESCE(ss.TotalDefectiveQty, 0)
            AS TotalDefectiveQty,

        ss.FinalDeliveryDate,

        CASE
            WHEN COALESCE(ss.TotalReceivedQty, 0) >= po.ordered_qty
                 AND ss.FinalDeliveryDate IS NOT NULL
            THEN 1
            ELSE 0
        END AS IsCompleted,

        CASE
            WHEN COALESCE(ss.TotalReceivedQty, 0) >= po.ordered_qty
                 AND ss.FinalDeliveryDate IS NOT NULL
                 AND ss.FinalDeliveryDate <= po.promised_date
            THEN 1
            ELSE 0
        END AS IsOnTime

    FROM PurchaseOrders po
    LEFT JOIN ShipmentSummary ss
        ON po.po_id = ss.po_id
)

SELECT
    s.supplier_id,
    s.country,

    COUNT(*) AS TotalPOs,

    SUM(IsCompleted) AS CompletedPOs,

    SUM(CASE
        WHEN IsCompleted = 1 AND IsOnTime = 1
        THEN 1 ELSE 0
    END) AS OnTimePOs,

    CAST(
        SUM(CASE
            WHEN IsCompleted = 1 AND IsOnTime = 1
            THEN 1.0 ELSE 0
        END) * 100.0
        / NULLIF(SUM(IsCompleted), 0)
        AS DECIMAL(10,2)
    ) AS OTD_Percentage,

    AVG(
        CASE
            WHEN IsCompleted = 1
            THEN CAST(
                DATEDIFF(
                    DAY,
                    po.order_date,
                    po.FinalDeliveryDate
                ) AS DECIMAL(10,2)
            )
        END
    ) AS AverageLeadTime,

    SUM(po.TotalReceivedQty) AS TotalReceivedQty,

    SUM(po.TotalDefectiveQty) AS TotalDefectiveQty,

    CAST(
        SUM(po.TotalDefectiveQty) * 100.0
        / NULLIF(SUM(po.TotalReceivedQty), 0)
        AS DECIMAL(10,2)
    ) AS DefectRate

FROM PurchaseOrderPerformance po
JOIN Suppliers s
    ON po.supplier_id = s.supplier_id

GROUP BY
    s.supplier_id,
    s.country;

SELECT *
FROM dbo.vw_SupplierPerformance
ORDER BY OTD_Percentage DESC;

SELECT
    SUM(TotalPOs) AS TotalPOs,
    SUM(CompletedPOs) AS CompletedPOs,
    SUM(OnTimePOs) AS OnTimePOs,
    SUM(TotalReceivedQty) AS ReceivedUnits,
    SUM(TotalDefectiveQty) AS DefectiveUnits
FROM dbo.vw_SupplierPerformance;



