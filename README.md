# RetailOrbit Admin

Browser-based administration dashboard for the RetailOrbit supermarket platform (branches, warehouses, POS terminals). Flutter Web.

It is an independent app with its own name, theme, config and deployment.

## A quick look

[![Video demo of the RetailOrbit platform](https://img.youtube.com/vi/7A5gG30RZvY/hqdefault.jpg)](https://youtu.be/7A5gG30RZvY)

*Video demo of the platform.*

The home page opens with how today is going: sales, profit, cash and customer debts, then sales by hour, terminal status, open shifts and items needing attention.

![Home dashboard with today's sales, sales by hour, terminals and items needing attention](docs/screenshots/01-dashboard.png)

The catalog shows products as cards with photos, prices and status.

![Product catalog as a grid of cards with photos and prices](docs/screenshots/02-products.png)

Reports cover sales per product and branch, with filters and CSV or PDF export.

![Products sales report with totals and a table per product and branch](docs/screenshots/03-products-sales.png)

Inventory tracks batches and expiry dates, so stock that is about to expire stands out.

![Batches and expiry table with days left and status](docs/screenshots/04-batches-expiry.png)

Accounting includes a profit and loss statement compared with the previous period.

![Profit and loss statement for the selected period](docs/screenshots/05-profit-and-loss.png)

The interface also switches to Arabic, with a right-to-left layout.

*The screenshots use demo data.*

## Setup notes

- Backend: `../retailorbit` (local API at http://localhost:8084 once running)
- Run locally: `flutter run -d chrome --web-port=6001` (the portal uses port 6001; the POS app uses 6002)
- API base URL is read at runtime from `web/config.json`
- Brand colors live in `lib/theme/brand.dart`
