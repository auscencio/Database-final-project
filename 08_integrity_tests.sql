-- Each of the five statements below is MEANT TO FAIL.
-- Run after 03_hospital_demo.sql and 07_integrity_upgrade.sql, one at a time (Ctrl+Enter).
USE hospital_op_db;
SET @cancelled := (SELECT MAX(appointment_id) FROM appointment WHERE status = 'CANCELLED' AND appointment_id > 251640);
SET @rx := (SELECT MAX(prescription_id) FROM dispense_record);

-- T1 batch 73 belongs to medicine 25, not medicine 10
INSERT INTO dispense_record (prescription_id, medicine_id, batch_id, quantity, dispensed_at) VALUES (@rx, 10, 73, 1, NOW());
-- T2 consultation for a cancelled appointment
INSERT INTO consultation (appointment_id, diagnosis_code, consulted_at) VALUES (@cancelled, 'D001', NOW());
-- T3 bill for a cancelled appointment
INSERT INTO bill (appointment_id, consultation_fee) VALUES (@cancelled, 20);
-- T4 re-opening a cancelled appointment
UPDATE appointment SET status = 'BOOKED' WHERE appointment_id = @cancelled;
-- T5 adding an item to a dispensed prescription
INSERT INTO prescription_item (prescription_id, medicine_id, quantity) VALUES (@rx, 11, 1);
