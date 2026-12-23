-- Integrity upgrade added after review. Run ONCE, after 01_hospital_build.sql.
-- It only adds constraints and triggers; no table or row is dropped or changed.
USE hospital_op_db;

-- 1. The batch on a dispense record must belong to the medicine on that record
ALTER TABLE medicine_batch ADD UNIQUE KEY uq_batch_medicine (batch_id, medicine_id);
ALTER TABLE dispense_record ADD CONSTRAINT fk_dispense_batch_medicine
  FOREIGN KEY (batch_id, medicine_id) REFERENCES medicine_batch (batch_id, medicine_id);

-- 2. Fees on a bill cannot be negative
ALTER TABLE bill ADD CONSTRAINT chk_bill_fees
  CHECK (consultation_fee >= 0 AND medicine_fee >= 0);

DELIMITER $$
-- 3. No consultation for a cancelled or missed appointment
CREATE TRIGGER trg_consultation_guard BEFORE INSERT ON consultation FOR EACH ROW
BEGIN
  IF (SELECT status FROM appointment WHERE appointment_id = NEW.appointment_id)
     IN ('CANCELLED', 'NO_SHOW') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This appointment cannot have a consultation';
  END IF;
END$$

-- 4. No bill for a cancelled or missed appointment
CREATE TRIGGER trg_bill_guard BEFORE INSERT ON bill FOR EACH ROW
BEGIN
  IF (SELECT status FROM appointment WHERE appointment_id = NEW.appointment_id)
     IN ('CANCELLED', 'NO_SHOW') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This appointment cannot be billed';
  END IF;
END$$

-- 5. Only a BOOKED appointment may change status
CREATE TRIGGER trg_appt_status_guard BEFORE UPDATE ON appointment FOR EACH ROW
BEGIN
  IF OLD.status <> 'BOOKED' AND NEW.status <> OLD.status THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A closed appointment cannot change status';
  END IF;
END$$

-- 6. No new item on a prescription that has already been dispensed
CREATE TRIGGER trg_rx_item_guard BEFORE INSERT ON prescription_item FOR EACH ROW
BEGIN
  IF (SELECT status FROM prescription WHERE prescription_id = NEW.prescription_id)
     = 'DISPENSED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This prescription has already been dispensed';
  END IF;
END$$
DELIMITER ;
