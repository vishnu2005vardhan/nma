-- ================================
-- SMART PARKING SYSTEM DATABASE
-- FULL SQL SCHEMA
-- ================================

DROP DATABASE IF EXISTS smart_parking;
CREATE DATABASE smart_parking;
USE smart_parking;

-- ================================
-- 1. USERS TABLE
-- ================================
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone VARCHAR(15) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ================================
-- 2. LEVELS (Basement levels)
-- ================================
CREATE TABLE parking_levels (
    level_id INT AUTO_INCREMENT PRIMARY KEY,
    level_name VARCHAR(50) NOT NULL,
    description TEXT
);

INSERT INTO parking_levels (level_name) VALUES
('BASEMENT 1'), ('BASEMENT 2'), ('BASEMENT 3');

-- ================================
-- 3. SECTIONS (A, B, C)
-- ================================
CREATE TABLE sections (
    section_id INT AUTO_INCREMENT PRIMARY KEY,
    level_id INT NOT NULL,
    section_name VARCHAR(10) NOT NULL,
    FOREIGN KEY (level_id) REFERENCES parking_levels(level_id)
);

INSERT INTO sections (level_id, section_name)
SELECT level_id, 'A' FROM parking_levels;
INSERT INTO sections (level_id, section_name)
SELECT level_id, 'B' FROM parking_levels;
INSERT INTO sections (level_id, section_name)
SELECT level_id, 'C' FROM parking_levels;

-- ================================
-- 4. SLOTS (CAR / EV / BIKE / BIKE_EV)
-- ================================
CREATE TABLE slots (
    slot_id INT AUTO_INCREMENT PRIMARY KEY,
    section_id INT NOT NULL,
    slot_number VARCHAR(20) NOT NULL,
    slot_type ENUM('CAR', 'CAR_EV', 'BIKE', 'BIKE_EV') NOT NULL,
    status ENUM('AVAILABLE', 'BOOKED') DEFAULT 'AVAILABLE',
    color VARCHAR(20) DEFAULT 'GREEN',
    FOREIGN KEY (section_id) REFERENCES sections(section_id)
);

-- SAMPLE 10 CAR SLOTS PER SECTION
INSERT INTO slots (section_id, slot_number, slot_type)
SELECT section_id, CONCAT('C', FLOOR(RAND()*1000)), 'CAR'
FROM sections ORDER BY section_id LIMIT 30;

-- EV SLOTS (only in Section C)
INSERT INTO slots (section_id, slot_number, slot_type)
SELECT section_id, CONCAT('EV', FLOOR(RAND()*1000)), 'CAR_EV'
FROM sections WHERE section_name='C';

-- BIKE SLOTS (1 row small bike slots per level)
INSERT INTO slots (section_id, slot_number, slot_type)
SELECT section_id, CONCAT('B', FLOOR(RAND()*1000)), 'BIKE'
FROM sections WHERE section_name='A';

-- BIKE EV SLOTS
INSERT INTO slots (section_id, slot_number, slot_type)
SELECT section_id, CONCAT('BEV', FLOOR(RAND()*1000)), 'BIKE_EV'
FROM sections WHERE section_name='A';

-- ================================
-- 5. BOOKINGS TABLE
-- ================================
CREATE TABLE bookings (
    booking_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    slot_id INT NOT NULL,
    start_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    end_time TIMESTAMP NULL,
    status ENUM('ACTIVE','CANCELLED') DEFAULT 'ACTIVE',
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (slot_id) REFERENCES slots(slot_id)
);

-- ================================
-- 6. PAYMENT TABLE
-- ================================
CREATE TABLE payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    booking_id INT NOT NULL,
    upi_id VARCHAR(50),
    payment_app ENUM('GPAY','PHONEPE','PAYTM','WALLET') NULL,
    amount DECIMAL(10,2) NOT NULL,
    status ENUM('PENDING','SUCCESS','FAILED') DEFAULT 'PENDING',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (booking_id) REFERENCES bookings(booking_id)
);

-- ================================
-- 7. TRANSACTIONS TABLE
-- ================================
CREATE TABLE transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    payment_id INT NOT NULL,
    transaction_ref VARCHAR(200),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (payment_id) REFERENCES payments(payment_id)
);

-- ================================
-- 8. TRIGGER – AUTOMATIC COLOR CHANGE
-- ================================
DELIMITER $$

CREATE TRIGGER update_slot_color_after_status
BEFORE UPDATE ON slots
FOR EACH ROW
BEGIN
    IF NEW.status = 'BOOKED' THEN
        IF NEW.slot_type IN ('CAR_EV','BIKE_EV') THEN
            SET NEW.color = 'RED';
        ELSE
            SET NEW.color = 'RED';
        END IF;
    ELSE
        -- AVAILABLE COLOR RULES
        IF NEW.slot_type IN ('CAR_EV','BIKE_EV') THEN
            SET NEW.color = 'BLUE';
        ELSEIF NEW.slot_type IN ('BIKE','BIKE_EV') THEN
            SET NEW.color = 'YELLOW';
        ELSE
            SET NEW.color = 'GREEN';
        END IF;
    END IF;
END $$

DELIMITER ;

-- ================================
-- 9. TRIGGER – PREVENT BOOKING SAME SLOT TWICE
-- ================================
DELIMITER $$

CREATE TRIGGER check_slot_availability_before_booking
BEFORE INSERT ON bookings
FOR EACH ROW
BEGIN
    DECLARE slotStatus VARCHAR(20);

    SELECT status INTO slotStatus FROM slots WHERE slot_id = NEW.slot_id;

    IF slotStatus <> 'AVAILABLE' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Slot is not available for booking';
    END IF;
END $$

DELIMITER ;

-- ================================
-- 10. UPDATE SLOT STATUS WHEN BOOKED
-- ================================
UPDATE slots SET status='AVAILABLE';
