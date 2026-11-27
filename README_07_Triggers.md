# Module 07: Triggers
**Mini project:** Inventory Management with Audit Trail
**Script:** `07_triggers_inventory_audit.sql`
**Database created:** `m7_inventory_db`

## What this project does
Every insert, update and delete on `products` is validated and recorded in `product_audit` automatically.

## Triggers
| Trigger | When | What it does |
|---|---|---|
| `trg_products_bi` | BEFORE INSERT | Rejects bad price or stock, uppercases the name, sets stock status |
| `trg_products_ai` | AFTER INSERT | Writes an audit row |
| `trg_products_bu` | BEFORE UPDATE | Blocks negative stock or price, refreshes stock status |
| `trg_products_au` | AFTER UPDATE | Audits old and new values |
| `trg_products_bd` | BEFORE DELETE | Blocks deleting a product that still has stock |
| `trg_products_ad` | AFTER DELETE | Audits the deleted row |

## MySQL differences to explain
- **Row-level only:** MySQL has `FOR EACH ROW` triggers only. There are no statement-level triggers.
- **No INSTEAD OF triggers:** use a stored procedure or a BEFORE trigger with `SIGNAL`.
- **Mutating table:** a trigger that changes the same table that fired it gives error 1442. The fix used here is to set `NEW.column` in BEFORE triggers.

## How to run
Execute the whole file.

## What you should see
- Products appear in capital letters (LAPTOP, MOUSE, PRINTER) and stock status is filled in.
- After the stock update, laptop shows LOW.
- `sp_try_invalid_operations()` shows three messages: price must be greater than zero, stock cannot be negative, cannot delete a product that still has stock.
- The printer (stock 0) deletes successfully.
- `product_audit` lists every action. `SHOW TRIGGERS` lists all six triggers.
