-- =====================================================================
-- Hospital outpatient appointment and pharmacy management database
-- Database Systems course project, MySQL 8.0. All data is synthetic.
-- =====================================================================
DROP DATABASE IF EXISTS hospital_op_db;
CREATE DATABASE hospital_op_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE hospital_op_db;
SET SESSION cte_max_recursion_depth = 200000;
SET @old_safe := @@SQL_SAFE_UPDATES;
SET SQL_SAFE_UPDATES = 0;   -- bulk updates below

CREATE TABLE department (
  department_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  department_name VARCHAR(60) NOT NULL UNIQUE,
  floor_no TINYINT UNSIGNED NOT NULL
);
CREATE TABLE doctor (
  doctor_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  department_id INT UNSIGNED NOT NULL,
  full_name VARCHAR(80) NOT NULL,
  title ENUM('Resident','Attending','Associate Chief','Chief') NOT NULL,
  consultation_fee DECIMAL(8,2) NOT NULL CHECK (consultation_fee >= 0),
  FOREIGN KEY (department_id) REFERENCES department(department_id)
);
CREATE TABLE patient (
  patient_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(80) NOT NULL,
  gender ENUM('F','M') NOT NULL,
  birth_date DATE NOT NULL,
  phone VARCHAR(20) NOT NULL,
  registered_on DATE NOT NULL
);
CREATE TABLE schedule_slot (
  slot_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  doctor_id INT UNSIGNED NOT NULL,
  slot_date DATE NOT NULL,
  start_time TIME NOT NULL,
  capacity SMALLINT UNSIGNED NOT NULL,
  booked_count SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_doctor_session (doctor_id, slot_date, start_time),
  CONSTRAINT chk_capacity CHECK (booked_count <= capacity),
  FOREIGN KEY (doctor_id) REFERENCES doctor(doctor_id)
);
CREATE TABLE appointment (
  appointment_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slot_id INT UNSIGNED NOT NULL,
  patient_id INT UNSIGNED NOT NULL,
  queue_no SMALLINT UNSIGNED NOT NULL,
  status ENUM('BOOKED','COMPLETED','CANCELLED','NO_SHOW') NOT NULL DEFAULT 'BOOKED',
  booked_at DATETIME NOT NULL,
  -- NULL for cancelled rows, so a patient may book again after cancelling
  active_flag TINYINT GENERATED ALWAYS AS (IF(status = 'CANCELLED', NULL, 1)) STORED,
  UNIQUE KEY uq_one_active_booking (slot_id, patient_id, active_flag),
  UNIQUE KEY uq_queue (slot_id, queue_no),
  FOREIGN KEY (slot_id) REFERENCES schedule_slot(slot_id),
  FOREIGN KEY (patient_id) REFERENCES patient(patient_id)
);
CREATE TABLE diagnosis (
  diagnosis_code CHAR(4) PRIMARY KEY,
  description VARCHAR(100) NOT NULL
);
CREATE TABLE consultation (
  consultation_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL UNIQUE,
  diagnosis_code CHAR(4) NOT NULL,
  consulted_at DATETIME NOT NULL,
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id),
  FOREIGN KEY (diagnosis_code) REFERENCES diagnosis(diagnosis_code)
);
CREATE TABLE medicine (
  medicine_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  medicine_name VARCHAR(80) NOT NULL UNIQUE,
  unit VARCHAR(20) NOT NULL,
  unit_price DECIMAL(8,2) NOT NULL CHECK (unit_price > 0),
  reorder_level INT UNSIGNED NOT NULL
);
CREATE TABLE medicine_batch (
  batch_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  medicine_id INT UNSIGNED NOT NULL,
  batch_no VARCHAR(20) NOT NULL,
  expiry_date DATE NOT NULL,
  quantity INT NOT NULL,
  UNIQUE KEY uq_batch (medicine_id, batch_no),
  CONSTRAINT chk_stock CHECK (quantity >= 0),
  FOREIGN KEY (medicine_id) REFERENCES medicine(medicine_id)
);
CREATE TABLE prescription (
  prescription_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  consultation_id INT UNSIGNED NOT NULL UNIQUE,
  status ENUM('ISSUED','DISPENSED') NOT NULL DEFAULT 'ISSUED',
  issued_at DATETIME NOT NULL,
  FOREIGN KEY (consultation_id) REFERENCES consultation(consultation_id)
);
CREATE TABLE prescription_item (
  prescription_id INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
  unit_price DECIMAL(8,2) NOT NULL DEFAULT 0 CHECK (unit_price > 0),
  PRIMARY KEY (prescription_id, medicine_id),
  FOREIGN KEY (prescription_id) REFERENCES prescription(prescription_id),
  FOREIGN KEY (medicine_id) REFERENCES medicine(medicine_id)
);
CREATE TABLE dispense_record (
  dispense_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  prescription_id INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  batch_id INT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
  dispensed_at DATETIME NOT NULL,
  FOREIGN KEY (prescription_id, medicine_id) REFERENCES prescription_item(prescription_id, medicine_id),
  FOREIGN KEY (batch_id) REFERENCES medicine_batch(batch_id)
);
CREATE TABLE bill (
  bill_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL UNIQUE,
  consultation_fee DECIMAL(10,2) NOT NULL,
  medicine_fee DECIMAL(10,2) NOT NULL DEFAULT 0,
  total_fee DECIMAL(10,2) GENERATED ALWAYS AS (consultation_fee + medicine_fee) STORED,
  status ENUM('UNPAID','PAID') NOT NULL DEFAULT 'UNPAID',
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id)
);
CREATE TABLE appointment_log (
  log_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL,
  old_status VARCHAR(10) NOT NULL,
  new_status VARCHAR(10) NOT NULL,
  changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id)
);

-- ---------------- SAMPLE DATA (deterministic) ----------------
CREATE TABLE seq (n INT UNSIGNED PRIMARY KEY);
INSERT INTO seq WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM s WHERE n < 100000) SELECT n FROM s;

INSERT INTO department (department_name, floor_no) VALUES
('Internal Medicine',2),('Surgery',3),('Paediatrics',1),('Obstetrics and Gynaecology',4),
('Orthopaedics',3),('Dermatology',2),('Ophthalmology',5),('Ear Nose and Throat',5),
('Cardiology',6),('Neurology',6),('Dentistry',1),('General Practice',1);

INSERT INTO doctor (department_id, full_name, title, consultation_fee)
SELECT 1 + (n-1) % 12, CONCAT('Doctor ', LPAD(n,3,'0')),
       ELT(1 + n % 4,'Resident','Attending','Associate Chief','Chief'),
       ELT(1 + n % 4, 10, 20, 35, 50)
FROM seq WHERE n <= 120 ORDER BY n;

INSERT INTO patient (full_name, gender, birth_date, phone, registered_on)
SELECT CONCAT('Patient ', LPAD(n,5,'0')), IF(CRC32(CONCAT('g',n)) % 2, 'F', 'M'),
       DATE_ADD('1940-01-01', INTERVAL CRC32(CONCAT('b',n)) % 30000 DAY),
       CONCAT('150', LPAD(n * 7919 % 100000000, 8, '0')),
       DATE_ADD('2024-01-01', INTERVAL CRC32(CONCAT('r',n)) % 365 DAY)
FROM seq WHERE n <= 40000 ORDER BY n;

-- two sessions per doctor per day, 2025-01-01 to 2027-03-31
INSERT INTO schedule_slot (doctor_id, slot_date, start_time, capacity)
SELECT d.doctor_id, DATE_ADD('2025-01-01', INTERVAL s.n - 1 DAY), t.start_time, 20
FROM seq s
JOIN doctor d
JOIN (SELECT CAST('08:30:00' AS TIME) AS start_time UNION ALL SELECT CAST('14:00:00' AS TIME)) t
WHERE s.n <= 820
ORDER BY s.n, d.doctor_id, t.start_time;

-- past appointments: one or two per session before December 2026
INSERT INTO appointment (slot_id, patient_id, queue_no, status, booked_at)
SELECT sl.slot_id,
       1 + (CRC32(CONCAT('p',sl.slot_id)) + q.n * 9973) % 40000,
       q.n,
       CASE WHEN CRC32(CONCAT('s',sl.slot_id,'-',q.n)) % 100 < 86 THEN 'COMPLETED'
            WHEN CRC32(CONCAT('s',sl.slot_id,'-',q.n)) % 100 < 94 THEN 'CANCELLED'
            ELSE 'NO_SHOW' END,
       TIMESTAMP(DATE_SUB(sl.slot_date, INTERVAL 1 + sl.slot_id % 7 DAY),
                 SEC_TO_TIME(28800 + CRC32(CONCAT('t',sl.slot_id,q.n)) % 36000))
FROM schedule_slot sl
JOIN seq q ON q.n <= 2 AND q.n <= 1 + sl.slot_id % 2
WHERE sl.slot_date < '2026-12-01'
ORDER BY sl.slot_id, q.n;

UPDATE schedule_slot sl
JOIN (SELECT slot_id, COUNT(*) AS c FROM appointment WHERE status <> 'CANCELLED' GROUP BY slot_id) a
  ON a.slot_id = sl.slot_id
SET sl.booked_count = a.c
WHERE sl.slot_id > 0;

INSERT INTO diagnosis VALUES
('D001','Upper respiratory infection'),('D002','Hypertension'),('D003','Type 2 diabetes'),
('D004','Gastritis'),('D005','Dermatitis'),('D006','Lower back pain'),('D007','Conjunctivitis'),
('D008','Migraine'),('D009','Dental caries'),('D010','Routine examination');

INSERT INTO consultation (appointment_id, diagnosis_code, consulted_at)
SELECT a.appointment_id, CONCAT('D', LPAD(1 + CRC32(CONCAT('d',a.appointment_id)) % 10, 3, '0')),
       TIMESTAMP(sl.slot_date, ADDTIME(sl.start_time, SEC_TO_TIME(a.queue_no * 600)))
FROM appointment a JOIN schedule_slot sl ON sl.slot_id = a.slot_id
WHERE a.status = 'COMPLETED' ORDER BY a.appointment_id;

INSERT INTO medicine (medicine_name, unit, unit_price, reorder_level)
SELECT CONCAT('Sample Medicine ', LPAD(n,3,'0')), ELT(1 + n % 3,'tablet box','bottle','tube'),
       3 + (CRC32(CONCAT('m',n)) % 9000)/100, 200
FROM seq WHERE n <= 300 ORDER BY n;

INSERT INTO medicine_batch (medicine_id, batch_no, expiry_date, quantity)
SELECT m.medicine_id, CONCAT('B', s.n),
       DATE_ADD('2027-01-01', INTERVAL (CRC32(CONCAT('e',m.medicine_id,'-',s.n)) % 700) DAY),
       IF(m.medicine_id % 25 = 0, 30, 400 + CRC32(CONCAT('k',m.medicine_id,s.n)) % 600)
FROM medicine m JOIN seq s ON s.n <= 3
ORDER BY m.medicine_id, s.n;

INSERT INTO prescription (consultation_id, status, issued_at)
SELECT consultation_id, 'DISPENSED', consulted_at FROM consultation
WHERE consultation_id % 10 < 7 ORDER BY consultation_id;

INSERT INTO prescription_item (prescription_id, medicine_id, quantity, unit_price)
SELECT p.prescription_id, m.medicine_id, 1 + CRC32(CONCAT('q',p.prescription_id,'-',s.n)) % 3, m.unit_price
FROM prescription p
JOIN seq s ON s.n <= 2 AND s.n <= 1 + p.prescription_id % 2
JOIN medicine m ON m.medicine_id = 1 + (CRC32(CONCAT('x',p.prescription_id)) + s.n * 37) % 300
ORDER BY p.prescription_id, m.medicine_id;

INSERT INTO bill (appointment_id, consultation_fee, medicine_fee, status)
SELECT a.appointment_id, d.consultation_fee, IFNULL(x.fee, 0), 'PAID'
FROM appointment a
JOIN consultation c ON c.appointment_id = a.appointment_id
JOIN schedule_slot sl ON sl.slot_id = a.slot_id
JOIN doctor d ON d.doctor_id = sl.doctor_id
LEFT JOIN (SELECT p.consultation_id, SUM(i.quantity * i.unit_price) AS fee
           FROM prescription p JOIN prescription_item i ON i.prescription_id = p.prescription_id
           GROUP BY p.consultation_id) x ON x.consultation_id = c.consultation_id
ORDER BY a.appointment_id;

DROP TABLE seq;
SET SQL_SAFE_UPDATES = @old_safe;

-- ---------------- VIEWS ----------------
CREATE VIEW v_doctor_session AS
SELECT sl.slot_id, d.full_name AS doctor, dp.department_name AS department,
       sl.slot_date, sl.start_time, sl.booked_count, sl.capacity - sl.booked_count AS places_left
FROM schedule_slot sl
JOIN doctor d ON d.doctor_id = sl.doctor_id
JOIN department dp ON dp.department_id = d.department_id;

CREATE VIEW v_low_stock AS
SELECT m.medicine_id, m.medicine_name, m.reorder_level,
       SUM(b.quantity) AS stock_on_hand, MIN(b.expiry_date) AS earliest_expiry
FROM medicine m JOIN medicine_batch b ON b.medicine_id = m.medicine_id
GROUP BY m.medicine_id, m.medicine_name, m.reorder_level
HAVING SUM(b.quantity) < m.reorder_level;

-- ---------------- TRIGGERS (created after the bulk load) ----------------
DELIMITER $$
CREATE TRIGGER trg_rx_price BEFORE INSERT ON prescription_item FOR EACH ROW
BEGIN
  IF NEW.unit_price = 0 THEN
    SET NEW.unit_price = (SELECT unit_price FROM medicine WHERE medicine_id = NEW.medicine_id);
  END IF;
END$$

CREATE TRIGGER trg_appt_log AFTER UPDATE ON appointment FOR EACH ROW
BEGIN
  IF OLD.status <> NEW.status THEN
    INSERT INTO appointment_log (appointment_id, old_status, new_status)
    VALUES (NEW.appointment_id, OLD.status, NEW.status);
  END IF;
END$$

-- ---------------- STORED PROCEDURES ----------------
CREATE PROCEDURE sp_book(IN p_patient INT UNSIGNED, IN p_slot INT UNSIGNED, OUT p_appt INT UNSIGNED)
BEGIN
  DECLARE v_booked, v_capacity, v_queue SMALLINT UNSIGNED;
  DECLARE v_date DATE;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  START TRANSACTION;
  SELECT booked_count, capacity, slot_date INTO v_booked, v_capacity, v_date
    FROM schedule_slot WHERE slot_id = p_slot FOR UPDATE;
  IF v_date IS NULL OR v_date < CURDATE() THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This session is not open for booking';
  END IF;
  IF v_booked >= v_capacity THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This session is fully booked';
  END IF;
  SELECT IFNULL(MAX(queue_no),0) + 1 INTO v_queue FROM appointment WHERE slot_id = p_slot;
  INSERT INTO appointment (slot_id, patient_id, queue_no, booked_at)
  VALUES (p_slot, p_patient, v_queue, NOW());
  SET p_appt = LAST_INSERT_ID();
  UPDATE schedule_slot SET booked_count = booked_count + 1 WHERE slot_id = p_slot;
  COMMIT;
END$$

CREATE PROCEDURE sp_cancel(IN p_appt INT UNSIGNED)
BEGIN
  DECLARE v_slot INT UNSIGNED;
  DECLARE v_status VARCHAR(10);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  START TRANSACTION;
  SELECT slot_id, status INTO v_slot, v_status
    FROM appointment WHERE appointment_id = p_appt FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'BOOKED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only a booked appointment can be cancelled';
  END IF;
  UPDATE appointment SET status = 'CANCELLED' WHERE appointment_id = p_appt;
  UPDATE schedule_slot SET booked_count = booked_count - 1 WHERE slot_id = v_slot;
  COMMIT;
END$$

-- dispense a prescription, taking the batch that expires first (FEFO)
CREATE PROCEDURE sp_dispense(IN p_rx INT UNSIGNED)
BEGIN
  DECLARE v_status VARCHAR(10);
  DECLARE v_med, v_batch INT UNSIGNED;
  DECLARE v_need, v_have, v_take INT;
  DECLARE v_done INT DEFAULT 0;
  DECLARE cur CURSOR FOR
    SELECT medicine_id, quantity FROM prescription_item
     WHERE prescription_id = p_rx ORDER BY medicine_id;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  START TRANSACTION;
  SELECT status INTO v_status FROM prescription WHERE prescription_id = p_rx FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'ISSUED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Prescription is not waiting to be dispensed';
  END IF;
  SET v_done = 0;
  OPEN cur;
  items: LOOP
    FETCH cur INTO v_med, v_need;
    IF v_done = 1 THEN LEAVE items; END IF;
    WHILE v_need > 0 DO
      SET v_batch = NULL;
      SELECT batch_id, quantity INTO v_batch, v_have FROM medicine_batch
       WHERE medicine_id = v_med AND quantity > 0 AND expiry_date > CURDATE()
       ORDER BY expiry_date, batch_id LIMIT 1 FOR UPDATE;
      SET v_done = 0;
      IF v_batch IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Not enough unexpired stock';
      END IF;
      SET v_take = LEAST(v_need, v_have);
      UPDATE medicine_batch SET quantity = quantity - v_take WHERE batch_id = v_batch;
      INSERT INTO dispense_record (prescription_id, medicine_id, batch_id, quantity, dispensed_at)
      VALUES (p_rx, v_med, v_batch, v_take, NOW());
      SET v_need = v_need - v_take;
    END WHILE;
  END LOOP;
  CLOSE cur;
  UPDATE prescription SET status = 'DISPENSED' WHERE prescription_id = p_rx;
  UPDATE bill b JOIN consultation c ON c.appointment_id = b.appointment_id
    JOIN prescription p ON p.consultation_id = c.consultation_id
     SET b.medicine_fee = (SELECT SUM(quantity * unit_price) FROM prescription_item
                            WHERE prescription_id = p_rx)
   WHERE p.prescription_id = p_rx;
  COMMIT;
END$$
DELIMITER ;

ANALYZE TABLE patient, schedule_slot, appointment, consultation, prescription, prescription_item, bill;

SELECT 'department' AS table_name, COUNT(*) AS row_count FROM department
UNION ALL SELECT 'doctor', COUNT(*) FROM doctor
UNION ALL SELECT 'patient', COUNT(*) FROM patient
UNION ALL SELECT 'schedule_slot', COUNT(*) FROM schedule_slot
UNION ALL SELECT 'appointment', COUNT(*) FROM appointment
UNION ALL SELECT 'consultation', COUNT(*) FROM consultation
UNION ALL SELECT 'prescription', COUNT(*) FROM prescription
UNION ALL SELECT 'prescription_item', COUNT(*) FROM prescription_item
UNION ALL SELECT 'medicine_batch', COUNT(*) FROM medicine_batch
UNION ALL SELECT 'bill', COUNT(*) FROM bill;
