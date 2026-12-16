# Inventory & Supplier Performance Analytics: data

Synthetic data for a portfolio project (not real companies). Period: 2025-01-01 to 2026-11-30. Currency: USD (assumed).

## Tables
| File | One row per | Key columns |
|---|---|---|
| Products | product | product_id, supplier_id, unit_cost, unit_price, reorder point, safety stock, min order qty (reorder, safety and MOQ are totals across warehouses, split about 50/30/20) |
| Suppliers | supplier | supplier_id, country, contracted_lead_time_days |
| Warehouses | warehouse | warehouse_id, region, capacity_units |
| PurchaseOrders | PO (one product) | po_id, order_date, promised_date, ordered_qty, status |
| Shipments | inbound shipment (a PO can have two) | po_id, ship_date, delivery_date, received_qty, defective_qty |
| InventorySnapshots | week (Monday, plus 2026-11-30) x product x warehouse | on_hand_qty, on_order_qty, inventory_value |
| Sales | day x product x warehouse with demand | units_demanded, units_sold, units_lost, revenue |

## Relationships
- Products.supplier_id -> Suppliers
- PurchaseOrders -> Suppliers, Products, Warehouses
- Shipments.po_id -> PurchaseOrders
- Sales and InventorySnapshots -> Products, Warehouses
- Add a Date table for time analysis.