-- ============================================================
-- SMART PARKING SYSTEM - COMPLETE DATABASE SCHEMA (FINAL)
-- Includes: Multi-level parking, EV sections, UPI payments,
-- booking validations, slot color triggers, constraints.
-- ============================================================

DROP DATABASE IF EXISTS smart_parking;
CREATE DATABASE smart_parking;
USE smart_parking;

-- ============================================================
-- 1. USERS TABLE
-- ============================================================
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    phone VARCHAR(15),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- 2. LEVELS (Basement 1,2,3)
-- ============================================================
CREATE TABLE parking_levels (
    level_id INT AUTO_INCREMENT PRIMARY KEY,
    level_name VARCHAR(50) NOT NULL,
    description TEXT
);

INSERT INTO parking_levels (level_name, description) VALUES
('BASEMENT 1', 'Main parking level'),
('BASEMENT 2', 'Extended parking level'),
('BASEMENT 3', 'Additional vehicle storage');

-- ============================================================
-- 3. SECTIONS (A,B,C per level)
-- Section C = EV SECTION
-- ============================================================
CREATE TABLE sections (
    section_id INT AUTO_INCREMENT PRIMARY KEY,
    level_id INT NOT NULL,
    section_name VARCHAR(10) NOT NULL,
    is_ev BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (level_id) REFERENCES parking_levels(level_id)
);

INSERT INTO sections (level_id, section_name, is_ev)
SELECT level_id, 'A', FALSE FROM parking_levels;
INSERT INTO sections (level_id, section_name, is_ev)
SELECT level_id, 'B', FALSE FROM parking_levels;
INSERT INTO sections (level_id, section_name, is_ev)
SELECT level_id, 'C', TRUE FROM parking_levels;

-- ============================================================
-- 4. SLOT TYPES
-- ============================================================
CREATE TABLE slot_types (
    slot_type_id INT AUTO_INCREMENT PRIMARY KEY,
    type_name VARCHAR(20) NOT NULL
);

INSERT INTO slot_types (type_name) VALUES
('CAR'),
('CAR_EV'),
('BIKE'),
('BIKE_EV');

-- ============================================================
-- 5. PARKING SLOTS
-- Color Logic:
-- AVAILABLE = GREEN/BLUE/YELLOW (depending on type)
-- BOOKED = RED
-- ============================================================
CREATE TABLE parking_slots (
    slot_id INT AUTO_INCREMENT PRIMARY KEY,
    section_id INT NOT NULL,
    slot_number VARCHAR(10) NOT NULL,
    slot_type_id INT NOT NULL,
    status ENUM('AVAILABLE', 'BOOKED') DEFAULT 'AVAILABLE',
    color VARCHAR(10),
    FOREIGN KEY (section_id) REFERENCES sections(section_id),
    FOREIGN KEY (slot_type_id) REFERENCES slot_types(slot_type_id)
);

-- AUTO-ASSIGN COLOR TRIGGER
DELIMITER $$
CREATE TRIGGER trg_set_slot_color
BEFORE INSERT ON parking_slots
FOR EACH ROW
BEGIN
    IF NEW.slot_type_id = 2 THEN -- CAR_EV
        SET NEW.color = 'BLUE';
    ELSEIF NEW.slot_type_id = 4 THEN -- BIKE_EV
        SET NEW.color = 'BLUE';
    ELSEIF NEW.slot_type_id = 3 THEN -- BIKE
        SET NEW.color = 'YELLOW';
    ELSE
        SET NEW.color = 'GREEN';
    END IF;
END$$
DELIMITER ;

-- CHANGE TO RED WHEN BOOKED
DELIMITER $$
CREATE TRIGGER trg_booked_color
BEFORE UPDATE ON parking_slots
FOR EACH ROW
BEGIN
    IF NEW.status = 'BOOKED' THEN
        SET NEW.color = 'RED';
    END IF;
END$$
DELIMITER ;

-- ============================================================
-- 6. BOOKINGS TABLE
-- Validations: No booking if slot unavailable
-- ============================================================
CREATE TABLE bookings (
    booking_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    slot_id INT NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NOT NULL,
    status ENUM('BOOKED','CANCELLED') DEFAULT 'BOOKED',
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (slot_id) REFERENCES parking_slots(slot_id)
);

-- VALIDATION TRIGGER — prevent booking unavailable slots
DELIMITER $$
CREATE TRIGGER trg_validate_booking
BEFORE INSERT ON bookings
FOR EACH ROW
BEGIN
    DECLARE slotStatus VARCHAR(20);
    SELECT status INTO slotStatus FROM parking_slots WHERE slot_id = NEW.slot_id;

    IF slotStatus <> 'AVAILABLE' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Slot is not available for booking';
    END IF;

    -- Auto-change slot to BOOKED
    UPDATE parking_slots SET status='BOOKED' WHERE slot_id = NEW.slot_id;
END$$
DELIMITER ;

-- ============================================================
-- 7. PAYMENTS TABLE
-- Stores UPI + payment mode
-- ============================================================
CREATE TABLE payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    booking_id INT NOT NULL,
    user_id INT NOT NULL,
    upi_id VARCHAR(80) NOT NULL,
    payment_app ENUM('GOOGLE_PAY','PHONEPE','PAYTM','WALLET') NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    status ENUM('PENDING','SUCCESS','FAILED') DEFAULT 'PENDING',
    FOREIGN KEY (booking_id) REFERENCES bookings(booking_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- REGEX VALIDATION FOR UPI
ALTER TABLE payments
ADD CONSTRAINT chk_upi_format CHECK (upi_id REGEXP '^[a-zA-Z0-9.-_]+@[a-zA-Z]+$');

-- ============================================================
-- 8. TRANSACTIONS
-- ============================================================
CREATE TABLE transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    payment_id INT NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    transaction_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (payment_id) REFERENCES payments(payment_id)
);

-- ============================================================
-- 9. SAMPLE INSERTS FOR SLOTS
-- (20 slots per section)
-- CAR, CAR_EV, BIKE, BIKE_EV
-- ============================================================

INSERT INTO parking_slots(section_id, slot_number, slot_type_id)
SELECT section_id, CONCAT('C', t.n),
CASE
    WHEN is_ev = TRUE THEN 2
    ELSE 1
END
FROM sections,
(SELECT 1 n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5) t
WHERE section_name = 'C';

INSERT INTO parking_slots(section_id, slot_number, slot_type_id)
SELECT section_id, CONCAT('B', t.n), 1
FROM sections,
(SELECT 1 n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5) t
WHERE section_name = 'B';

INSERT INTO parking_slots(section_id, slot_number, slot_type_id)
SELECT section_id, CONCAT('TW', t.n), 3
FROM sections,
(SELECT 1 n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5) t;

-- ============================================================
-- 10. QUERIES FOR BACKEND
-- ============================================================

-- Get all levels
SELECT * FROM parking_levels;

-- Get sections for a level
SELECT * FROM sections WHERE level_id = 1;

-- Get slots in a section
SELECT * FROM parking_slots WHERE section_id = 1;

-- Get all EV slots
SELECT * FROM parking_slots p
JOIN slot_types t ON p.slot_type_id = t.slot_type_id
WHERE t.type_name LIKE '%EV%';

-- Get bike slots
SELECT * FROM parking_slots WHERE slot_type_id IN (3,4);

-- Check available slots
SELECT * FROM parking_slots WHERE status='AVAILABLE';

-- Booking history
SELECT * FROM bookings WHERE user_id=1;

-- Payment info
SELECT * FROM payments WHERE booking_id=1;
