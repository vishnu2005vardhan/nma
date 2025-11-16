-- schema.sql
-- SmartPark MySQL schema with triggers, sample data, stored procedures, and example queries
-- Compatible with MySQL 8+

SET FOREIGN_KEY_CHECKS = 0;

DROP DATABASE IF EXISTS smartpark;
CREATE DATABASE smartpark CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
USE smartpark;

-- Users
CREATE TABLE users (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(200) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Levels (basements)
CREATE TABLE levels (
  id INT AUTO_INCREMENT PRIMARY KEY,
  level_number INT NOT NULL, -- 1 = Basement 1, 2 = Basement 2...
  name VARCHAR(100) NOT NULL,
  description VARCHAR(255),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (level_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Sections per level (A, B, C)
CREATE TABLE sections (
  id INT AUTO_INCREMENT PRIMARY KEY,
  level_id INT NOT NULL,
  code CHAR(1) NOT NULL, -- 'A','B','C'
  name VARCHAR(100),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_sections_level FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Slot types ENUM
CREATE TABLE slot_types (
  code VARCHAR(20) PRIMARY KEY, -- e.g. CAR, CAR_EV, BIKE, BIKE_EV
  description VARCHAR(100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO slot_types (code, description) VALUES
('CAR', 'Regular car slot'),
('CAR_EV', 'Car EV slot (charger nearby)'),
('BIKE', 'Two-wheeler slot'),
('BIKE_EV', 'Two-wheeler EV slot');

-- Slots
CREATE TABLE slots (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  level_id INT NOT NULL,
  section_id INT NOT NULL,
  slot_code VARCHAR(16) NOT NULL, -- e.g., A01, B12
  slot_number INT NOT NULL, -- numeric order
  slot_type VARCHAR(20) NOT NULL DEFAULT 'CAR', -- FK to slot_types
  status ENUM('AVAILABLE','BOOKED','OCCUPIED','RESERVED') NOT NULL DEFAULT 'AVAILABLE',
  color VARCHAR(20) DEFAULT 'GREEN', -- for UI: AVAILABLE=GREEN, BOOKED=RED, EV_AVAILABLE=BLUE, BIKE=YELLOW
  width_cm INT DEFAULT 240, -- slot width, bikes can be smaller
  depth_cm INT DEFAULT 480,
  metadata JSON DEFAULT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_slots_level FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE CASCADE,
  CONSTRAINT fk_slots_section FOREIGN KEY (section_id) REFERENCES sections(id) ON DELETE CASCADE,
  CONSTRAINT fk_slots_type FOREIGN KEY (slot_type) REFERENCES slot_types(code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ensure unique slot codes per level/section
CREATE UNIQUE INDEX ux_slots_level_section_code ON slots(level_id, section_id, slot_code);

-- EV chargers (nearby chargers mapped to slots or section)
CREATE TABLE ev_chargers (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  level_id INT NOT NULL,
  section_id INT NOT NULL,
  label VARCHAR(100),
  capacity INT DEFAULT 1, -- how many vehicles can charge at same time
  metadata JSON DEFAULT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_ev_level FOREIGN KEY (level_id) REFERENCES levels(id) ON DELETE CASCADE,
  CONSTRAINT fk_ev_section FOREIGN KEY (section_id) REFERENCES sections(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bookings
CREATE TABLE bookings (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  slot_id BIGINT NOT NULL,
  start_time DATETIME NOT NULL,
  end_time DATETIME NOT NULL,
  status ENUM('ACTIVE','COMPLETED','CANCELLED','EXPIRED') NOT NULL DEFAULT 'ACTIVE',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_bookings_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_bookings_slot FOREIGN KEY (slot_id) REFERENCES slots(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Payments
CREATE TABLE payments (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NULL,
  user_id BIGINT NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  method ENUM('UPI','WALLET','PHONEPE','GPAY','PAYTM') NOT NULL,
  upi_id VARCHAR(255) DEFAULT NULL,
  status ENUM('INITIATED','PROCESSING','SUCCESS','FAILED') NOT NULL DEFAULT 'INITIATED',
  transaction_ref VARCHAR(255) DEFAULT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_payments_booking FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL,
  CONSTRAINT fk_payments_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Wallets
CREATE TABLE wallets (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL UNIQUE,
  balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_wallets_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Transactions log
CREATE TABLE transactions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL,
  payment_id BIGINT NULL,
  booking_id BIGINT NULL,
  amount DECIMAL(10,2) NOT NULL,
  type ENUM('DEBIT','CREDIT') NOT NULL,
  note VARCHAR(255) DEFAULT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_trans_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_trans_payment FOREIGN KEY (payment_id) REFERENCES payments(id) ON DELETE SET NULL,
  CONSTRAINT fk_trans_booking FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Indexes helpful for queries
CREATE INDEX idx_slots_status_type ON slots(status, slot_type);
CREATE INDEX idx_bookings_slot_times ON bookings(slot_id, start_time, end_time, status);

SET FOREIGN_KEY_CHECKS = 1;

-- SAMPLE DATA: Levels, Sections, Slots, EV chargers, Users
INSERT INTO levels (level_number, name, description) VALUES
(1, 'Level 1', 'Basement 1'),
(2, 'Level 2', 'Basement 2'),
(3, 'Level 3', 'Basement 3');

-- sections A,B,C for each level
INSERT INTO sections (level_id, code, name)
SELECT l.id, s.code, CONCAT('Section ', s.code)
FROM levels l
CROSS JOIN (SELECT 'A' AS code UNION SELECT 'B' UNION SELECT 'C') s;

-- Create slots: for each level & section create sample slots.
-- Car grid: sections A & B have 12 car slots each; section C used for EV car slots + bike line
SET @slot_counter = 1;
-- Generate slots for demonstration using stored procedure-like approach with inserts
INSERT INTO slots (level_id, section_id, slot_code, slot_number, slot_type, status, color, width_cm, depth_cm)
SELECT l.id, sec.id, CONCAT(sec.code, LPAD(n.n,2,'0')) as slot_code, n.n as slot_number,
  CASE
    WHEN sec.code = 'C' AND n.n <= 6 THEN 'CAR_EV'
    WHEN sec.code = 'C' AND n.n > 6 AND n.n <= 9 THEN 'BIKE_EV'
    ELSE
      CASE WHEN sec.code = 'C' AND n.n > 9 THEN 'BIKE' ELSE 'CAR' END
  END as slot_type,
  'AVAILABLE',
  CASE
    WHEN sec.code = 'C' AND n.n <= 6 THEN 'BLUE'
    WHEN sec.code = 'C' AND n.n > 6 AND n.n <= 9 THEN 'YELLOW'
    WHEN sec.code = 'C' AND n.n > 9 THEN 'YELLOW'
    ELSE 'GREEN'
  END as color,
  CASE WHEN sec.code = 'C' AND n.n > 6 THEN 100 ELSE 240 END as width_cm,
  CASE WHEN sec.code = 'C' AND n.n > 6 THEN 200 ELSE 480 END as depth_cm
FROM levels l
JOIN sections sec ON sec.level_id = l.id
JOIN (
  SELECT 1 AS n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6
  UNION SELECT 7 UNION SELECT 8 UNION SELECT 9 UNION SELECT 10 UNION SELECT 11 UNION SELECT 12
) n
WHERE (sec.code IN ('A','B')) OR (sec.code = 'C');

-- Add EV chargers near section C for each level
INSERT INTO ev_chargers (level_id, section_id, label, capacity)
SELECT l.id, sec.id, CONCAT('EV Charger L', l.level_number, 'C'), 2
FROM levels l
JOIN sections sec ON sec.level_id = l.id AND sec.code = 'C';

-- Sample user
INSERT INTO users (full_name, email, password_hash) VALUES
('Test User','testuser@example.com','$2b$12$examplehashwillbereplaced'); -- password hash placeholder

INSERT INTO wallets (user_id, balance) VALUES (1, 500.00);

-- STORED PROCEDURE: Reserve Slot (atomic, prevents double booking)
DROP PROCEDURE IF EXISTS sp_reserve_slot;
DELIMITER $$
CREATE PROCEDURE sp_reserve_slot (
  IN p_user_id BIGINT,
  IN p_slot_id BIGINT,
  IN p_start DATETIME,
  IN p_end DATETIME,
  OUT p_booking_id BIGINT
)
BEGIN
  DECLARE v_conflicts INT DEFAULT 0;
  DECLARE v_status VARCHAR(20);
  START TRANSACTION;
    SELECT COUNT(*) INTO v_conflicts FROM bookings
      WHERE slot_id = p_slot_id
      AND status = 'ACTIVE'
      AND (p_start < end_time AND p_end > start_time);
    IF v_conflicts > 0 THEN
      SET p_booking_id = NULL;
      ROLLBACK;
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Slot is not available for booking';
    ELSE
      INSERT INTO bookings (user_id, slot_id, start_time, end_time, status)
      VALUES (p_user_id, p_slot_id, p_start, p_end, 'ACTIVE');
      SET p_booking_id = LAST_INSERT_ID();
      UPDATE slots s
        JOIN (SELECT slot_type FROM slots WHERE id = p_slot_id) st ON 1=1
        SET s.status = CASE WHEN s.id = p_slot_id THEN 'BOOKED' ELSE s.status END,
            s.color = CASE
              WHEN st.slot_type LIKE '%EV%' THEN 'BLUE'
              WHEN st.slot_type LIKE 'BIKE%' THEN 'YELLOW'
              ELSE 'RED'
            END
      WHERE s.id = p_slot_id;
    COMMIT;
    END IF;
END$$
DELIMITER ;

-- STORED PROCEDURE: Cancel Booking
DROP PROCEDURE IF EXISTS sp_cancel_booking;
DELIMITER $$
CREATE PROCEDURE sp_cancel_booking (
  IN p_booking_id BIGINT
)
BEGIN
  DECLARE v_slot BIGINT;
  DECLARE v_slot_type VARCHAR(20);
  START TRANSACTION;
    SELECT slot_id INTO v_slot FROM bookings WHERE id = p_booking_id FOR UPDATE;
    IF v_slot IS NULL THEN
      ROLLBACK;
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Booking not found';
    END IF;
    UPDATE bookings SET status = 'CANCELLED' WHERE id = p_booking_id;
    SELECT slot_type INTO v_slot_type FROM slots WHERE id = v_slot;
    UPDATE slots SET status = 'AVAILABLE',
      color = CASE WHEN v_slot_type LIKE '%EV%' THEN 'BLUE' WHEN v_slot_type LIKE 'BIKE%' THEN 'YELLOW' ELSE 'GREEN' END
    WHERE id = v_slot;
  COMMIT;
END$$
DELIMITER ;

-- TRIGGERS
-- Prevent overlapping bookings at insert
DROP TRIGGER IF EXISTS trg_bookings_before_insert;
DELIMITER $$
CREATE TRIGGER trg_bookings_before_insert
BEFORE INSERT ON bookings
FOR EACH ROW
BEGIN
  DECLARE v_count INT;
  SELECT COUNT(*) INTO v_count FROM bookings
    WHERE slot_id = NEW.slot_id
      AND status = 'ACTIVE'
      AND (NEW.start_time < end_time AND NEW.end_time > start_time);
  IF v_count > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Slot is not available for booking';
  END IF;
END$$
DELIMITER ;

-- After insert: update slot status and color
DROP TRIGGER IF EXISTS trg_bookings_after_insert;
DELIMITER $$
CREATE TRIGGER trg_bookings_after_insert
AFTER INSERT ON bookings
FOR EACH ROW
BEGIN
  DECLARE stype VARCHAR(20);
  SELECT slot_type INTO stype FROM slots WHERE id = NEW.slot_id;
  UPDATE slots SET status = 'BOOKED',
    color = CASE WHEN stype LIKE '%EV%' THEN 'BLUE' WHEN stype LIKE 'BIKE%' THEN 'YELLOW' ELSE 'RED' END
  WHERE id = NEW.slot_id;
END$$
DELIMITER ;

-- After update booking: if cancelled or completed, free slot
DROP TRIGGER IF EXISTS trg_bookings_after_update;
DELIMITER $$
CREATE TRIGGER trg_bookings_after_update
AFTER UPDATE ON bookings
FOR EACH ROW
BEGIN
  DECLARE stype VARCHAR(20);
  IF OLD.status <> NEW.status THEN
    IF NEW.status IN ('CANCELLED','COMPLETED','EXPIRED') THEN
      SELECT slot_type INTO stype FROM slots WHERE id = NEW.slot_id;
      UPDATE slots SET status = 'AVAILABLE',
        color = CASE WHEN stype LIKE '%EV%' THEN 'BLUE' WHEN stype LIKE 'BIKE%' THEN 'YELLOW' ELSE 'GREEN' END
      WHERE id = NEW.slot_id;
    ELSEIF NEW.status = 'ACTIVE' THEN
      SELECT slot_type INTO stype FROM slots WHERE id = NEW.slot_id;
      UPDATE slots SET status = 'BOOKED',
        color = CASE WHEN stype LIKE '%EV%' THEN 'BLUE' WHEN stype LIKE 'BIKE%' THEN 'YELLOW' ELSE 'RED' END
      WHERE id = NEW.slot_id;
    END IF;
  END IF;
END$$
DELIMITER ;

-- Payment validation trigger (UPI regex when method = 'UPI')
DROP TRIGGER IF EXISTS trg_payments_before_insert;
DELIMITER $$
CREATE TRIGGER trg_payments_before_insert
BEFORE INSERT ON payments
FOR EACH ROW
BEGIN
  IF NEW.amount <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid payment amount';
  END IF;
  IF NEW.method = 'UPI' THEN
    IF NEW.upi_id IS NULL OR NEW.upi_id = '' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'UPI ID required for UPI payments';
    END IF;
    IF NOT (NEW.upi_id REGEXP '^[A-Za-z0-9._%+-]{2,256}@[a-zA-Z]{2,}$') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid UPI ID format';
    END IF;
  END IF;
END$$
DELIMITER ;

-- Example queries (to be run by developer/admin)
-- Get Available Slots
-- SELECT * FROM slots WHERE status = 'AVAILABLE';

-- Get EV only slots (car ev and bike ev)
-- SELECT * FROM slots WHERE slot_type IN ('CAR_EV','BIKE_EV') AND status = 'AVAILABLE';

-- Get Bike slots
-- SELECT * FROM slots WHERE slot_type IN ('BIKE','BIKE_EV') AND status = 'AVAILABLE';

-- Booking flow example (call stored procedure)
-- CALL sp_reserve_slot(1, 5, '2025-11-20 10:00:00', '2025-11-20 12:00:00', @booking_id);
-- SELECT @booking_id;

-- Cancellation example
-- CALL sp_cancel_booking(123);

-- PAYMENT flow example:
-- INSERT INTO payments (booking_id, user_id, amount, method, upi_id, status) VALUES (1,1,150.00,'UPI','name@upi','INITIATED');
-- UPDATE payments SET status='SUCCESS', transaction_ref='TXN12345' WHERE id = 1;
-- INSERT INTO transactions (user_id, payment_id, booking_id, amount, type, note) VALUES (1,1,1,150.00,'DEBIT','Booking payment');

-- UPGRADE / MIGRATION: For adding JWTs, rate-limiting, bcrypt etc. do in application layer.

-- SAMPLE QUERY SET (useful)
-- 1) Fetch levels
-- SELECT id, level_number, name FROM levels ORDER BY level_number;

-- 2) Fetch sections for level
-- SELECT s.id, s.code, s.name FROM sections s WHERE s.level_id = ? ORDER BY s.code;

-- 3) Fetch slots for section
-- SELECT * FROM slots WHERE section_id = ? ORDER BY slot_number;

-- 4) Fetch slots by type
-- SELECT * FROM slots WHERE slot_type = 'CAR' AND status = 'AVAILABLE';

-- 5) Get rough navigation path placeholder (backend should compute geometry)
-- SELECT level_id, section_id, slot_code FROM slots WHERE id = ?;

-- SAMPLE: Create test bookings and payments to verify triggers
INSERT INTO bookings (user_id, slot_id, start_time, end_time, status) VALUES
(1, (SELECT id FROM slots LIMIT 1), NOW() + INTERVAL 1 HOUR, NOW() + INTERVAL 2 HOUR, 'ACTIVE');

-- Attempt conflicting booking (should fail if tried manually)
-- INSERT INTO bookings (user_id, slot_id, start_time, end_time, status) VALUES (1, <same_slot>, '2025-11-20 10:30:00', '2025-11-20 11:30:00', 'ACTIVE');

-- Example payment (UPI validation)
-- INSERT INTO payments (booking_id, user_id, amount, method, upi_id) VALUES (1,1,150.00,'UPI','name@upi');

-- CLEANUP helper (optional)
-- DROP PROCEDURE IF EXISTS sp_reserve_slot;
-- DROP PROCEDURE IF EXISTS sp_cancel_booking;

-- End of schema.sql
