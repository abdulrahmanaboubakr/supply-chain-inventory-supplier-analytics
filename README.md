# How the metrics are defined

| Metric | Definition |
|---|---|
| Inventory turnover | Cost of goods sold divided by average weekly inventory value, annualized |
| Days on hand | 365 divided by turnover |
| Stockout rate | Units lost to stockouts divided by units demanded |
| Days of cover | Units on hand divided by average daily demand over the last 30 days |
| Slow-moving | More than 120 days of cover |
| Needs replenishing | Days of cover below the product's average supplier lead time |
| On-time delivery | Share of fully received orders whose last delivery arrived on or before the promised date |
| Defect rate | Defective units divided by received units |
| Reliability score | 50% on-time delivery + 30% quality (0 at a 5% defect rate) + 20% lead-time consistency |
| ABC class | Products ranked by cost of goods sold. A = running total within 80%, B = within 95%, C = the rest |

# Insights


## Headline numbers

| Area | Metric | Value |
|---|---|---|
| Sales | Revenue | $8.93M |
| Inventory | Inventory value | $261K |
| Inventory | Days on hand (turnover 11.8) | 31 days |
| Inventory | Stockout rate | 2.1% |
| Suppliers | On-time delivery | 79% |
| Suppliers | Average lead time | 19 days |
| Suppliers | Defect rate | 1.9% |
| Suppliers | Reliability score (all orders) | 67 / 100 |

## Findings and recommended actions

| # | Finding | Evidence | Recommended action |
|---|---|---|---|
| 1 | Two suppliers drive most of the delivery risk | Delta Source Co (59% on-time, 4.8% defects) and Ionix Electronics (60% on-time, 5.1% defects) are the weakest on both measures. | Renegotiate service levels, add penalties, qualify a backup supplier. |
| 2 | Supplier delays reach the shelf | 19 of the 24 products with less stock cover than lead time come from suppliers below 80% on-time. Late orders arrive 7.5 days after the promised date on average. | Raise safety stock for products from unreliable suppliers, or order earlier. |
| 3 | Electronics stocks out most | 3.5% of demand lost, against 1.1% to 1.9% in other categories. Estimated lost sales: about $189K. | Increase safety stock and review reorder points for Electronics. |
| 4 | A-class items are at risk | 13 of the 24 products below lead-time cover are A-class. Cable D086 and Charger C056 have about 12 days of cover against a 38-day lead time. | Order A-class items first. |
| 5 | Stock is tied up in slow movers | 7 products hold more than 120 days of cover, about $25K of stock. The largest is Sensor D076 (284 days). | Pause reorders, review minimum order quantities. |
| 6 | Revenue is concentrated | Battery A021 and Gloves C054 earn 30% of revenue. 37 A-class products make up 81% of revenue. | Protect availability of top sellers and monitor A-class items closely. |

## Supporting detail


**Suppliers:** on-time delivery ranges from 59% to 93% and defect rates from 0.5% to 5.1%. Evergreen Supply is the strongest supplier overall.

**Products:** ABC classes are 37 / 34 / 29 products (A / B / C), holding 81% / 14% / 5% of revenue. Demand is moderately variable week to week (median coefficient of variation 0.30).



## ِAssumptions and considerations 
- The first weeks of inventory include a starting stock buffer, so average inventory is slightly overstated and turnover slightly understated.
- Slow-moving and replenishment counts depend on the 30-day demand window and change with a different window.
- Lost sales are estimated at selling price.
