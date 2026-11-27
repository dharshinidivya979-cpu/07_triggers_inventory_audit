-- =====================================================================
-- MODULE 07 : TRIGGERS
-- MINI PROJECT : Inventory Management with Audit Trail
-- Concepts : BEFORE / AFTER triggers, INSERT / UPDATE / DELETE triggers,
--            row-level triggers, statement-level, INSTEAD OF, mutating table
-- MySQL notes:
--   * MySQL supports ONLY row-level triggers (FOR EACH ROW).
--     A statement-level trigger is emulated by logging once in the calling procedure.
--   * MySQL has NO INSTEAD OF triggers. Emulate with a stored procedure
--     (or BEFORE trigger + SIGNAL) and give users the procedure instead of the table.
--   * "Mutating table" in Oracle -> MySQL error 1442 if a trigger updates the
--     SAME table that fired it. Update other tables, or set NEW.column in BEFORE triggers.
-- =====================================================================
SET SQL_SAFE_UPDATES = 0;
DROP DATABASE IF EXISTS m7_inventory_db;
CREATE DATABASE m7_inventory_db;
USE m7_inventory_db;

CREATE TABLE products (
    prod_id       INT PRIMARY KEY AUTO_INCREMENT,
    product_name  VARCHAR(60) NOT NULL,
    price         DECIMAL(10,2) NOT NULL,
    stock         INT NOT NULL,
    stock_status  VARCHAR(10)
);

CREATE TABLE product_audit (
    audit_id     INT PRIMARY KEY AUTO_INCREMENT,
    prod_id      INT,
    action_type  VARCHAR(10),
    old_stock    INT,
    new_stock    INT,
    old_price    DECIMAL(10,2),
    new_price    DECIMAL(10,2),
    action_by    VARCHAR(100),
    action_time  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DELIMITER $$

-- ---------------------------------------------------------------------
-- BEFORE INSERT : validate and clean data (can modify NEW.*)
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_products_bi
BEFORE INSERT ON products
FOR EACH ROW
BEGIN
    IF NEW.price <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Price must be greater than zero';
    END IF;
    IF NEW.stock < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stock cannot be negative';
    END IF;
    SET NEW.product_name = UPPER(NEW.product_name);
    SET NEW.stock_status = IF(NEW.stock < 5, 'LOW', 'OK');
END$$

-- AFTER INSERT : write audit row
CREATE TRIGGER trg_products_ai
AFTER INSERT ON products
FOR EACH ROW
BEGIN
    INSERT INTO product_audit (prod_id, action_type, new_stock, new_price, action_by)
    VALUES (NEW.prod_id, 'INSERT', NEW.stock, NEW.price, CURRENT_USER());
END$$

-- ---------------------------------------------------------------------
-- BEFORE UPDATE : block negative stock, refresh status
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_products_bu
BEFORE UPDATE ON products
FOR EACH ROW
BEGIN
    IF NEW.stock < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stock cannot be negative';
    END IF;
    IF NEW.price <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Price must be greater than zero';
    END IF;
    SET NEW.stock_status = IF(NEW.stock < 5, 'LOW', 'OK');
END$$

-- AFTER UPDATE : audit old and new values
CREATE TRIGGER trg_products_au
AFTER UPDATE ON products
FOR EACH ROW
BEGIN
    INSERT INTO product_audit (prod_id, action_type, old_stock, new_stock, old_price, new_price, action_by)
    VALUES (NEW.prod_id, 'UPDATE', OLD.stock, NEW.stock, OLD.price, NEW.price, CURRENT_USER());
END$$

-- ---------------------------------------------------------------------
-- BEFORE DELETE : protect products that still have stock
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_products_bd
BEFORE DELETE ON products
FOR EACH ROW
BEGIN
    IF OLD.stock > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot delete a product that still has stock';
    END IF;
END$$

-- AFTER DELETE : audit the removed row
CREATE TRIGGER trg_products_ad
AFTER DELETE ON products
FOR EACH ROW
BEGIN
    INSERT INTO product_audit (prod_id, action_type, old_stock, old_price, action_by)
    VALUES (OLD.prod_id, 'DELETE', OLD.stock, OLD.price, CURRENT_USER());
END$$

-- ---------------------------------------------------------------------
-- Test procedure : runs INVALID operations and shows the trigger errors
-- without stopping the script (CONTINUE HANDLER)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_try_invalid_operations()
BEGIN
    DECLARE v_msg TEXT;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        SELECT v_msg AS trigger_blocked_with;
    END;

    INSERT INTO products (product_name, price, stock) VALUES ('Bad Price', -10, 5);
    UPDATE products SET stock = -3 WHERE prod_id = 1;
    DELETE FROM products WHERE prod_id = 1;       -- laptop still has stock
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- RUN
-- ---------------------------------------------------------------------
INSERT INTO products (product_name, price, stock) VALUES
('laptop', 55000, 10),
('mouse',  500,    3),
('printer',9000,   0);

SELECT * FROM products;                         -- names in UPPER case, status filled by trigger

UPDATE products SET stock = stock - 7 WHERE prod_id = 1;     -- laptop becomes LOW
UPDATE products SET price = 600 WHERE prod_id = 2;
SELECT * FROM products;

CALL sp_try_invalid_operations();               -- shows 3 blocked operations

DELETE FROM products WHERE prod_id = 3;         -- allowed : stock is 0

SELECT * FROM products;
SELECT * FROM product_audit ORDER BY audit_id;  -- full history from AFTER triggers
SHOW TRIGGERS;
