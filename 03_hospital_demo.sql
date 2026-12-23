-- Demonstration of the business rules. Run once after the build.
USE hospital_op_db;
SET @slot := (SELECT slot_id FROM schedule_slot
              WHERE doctor_id = 1 AND slot_date = CURDATE() AND start_time = '14:00:00');

-- A. Book two patients into today's afternoon session
CALL sp_book(101, @slot, @a1);
CALL sp_book(102, @slot, @a2);

-- B. The first patient is seen and receives a prescription
UPDATE appointment SET status = 'COMPLETED' WHERE appointment_id = @a1;
INSERT INTO consultation (appointment_id, diagnosis_code, consulted_at) VALUES (@a1, 'D001', NOW());
SET @c := LAST_INSERT_ID();
INSERT INTO prescription (consultation_id, issued_at) VALUES (@c, NOW());
SET @rx := LAST_INSERT_ID();
INSERT INTO prescription_item (prescription_id, medicine_id, quantity) VALUES (@rx, 25, 50), (@rx, 10, 2);
INSERT INTO bill (appointment_id, consultation_fee) VALUES (@a1, 20);

-- C. Dispense: the earliest-expiring batch is used first
CALL sp_dispense(@rx);

-- D. The second patient cancels
CALL sp_cancel(@a2);

SELECT r.medicine_id, b.batch_no, b.expiry_date, r.quantity AS dispensed, b.quantity AS left_in_batch
FROM dispense_record r JOIN medicine_batch b ON b.batch_id = r.batch_id
WHERE r.prescription_id = @rx ORDER BY r.medicine_id, b.expiry_date;

SELECT * FROM v_doctor_session WHERE slot_id = @slot;

SELECT appointment_id, old_status, new_status, changed_at
FROM appointment_log ORDER BY log_id DESC LIMIT 2;

SELECT * FROM v_low_stock ORDER BY stock_on_hand, medicine_id LIMIT 6;
