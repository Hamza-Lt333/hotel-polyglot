# M2 slides

## 1. Volume data
- 10,000 guests, 1,000,000 reservations (synthetic)
- One stay per 10-day slot: no overlap

## 2. Performance
- 67.76 to 1.07 ms, 68.55 to 0.93 ms, 158.30 to 20.93 ms (GIN)
- Trade-off: about 43 MB of extra indexes

## 3. Billing and views
- `calculate_bill`: room charge + services, no repeated join rows
- View (live) and materialized view (stored, needs REFRESH)

## 4. Security
- GRANT: tables and actions. RLS: rows
- Demo: `staff_h01_a` cannot see or check in hotel 2 bookings
- Limit: payments and services are not filtered

## 5. Room catalog (MongoDB)
- Flexible fields, read as one document
- Cost: no foreign keys, consistency is our job
