-- Rollback and expiry tests. Run on a fresh build, one statement at a time (Ctrl+Enter).
-- The first CALL sp_dispense and the last one are MEANT TO FAIL.
USE hospital_op_db;
SET @slot := (SELECT slot_id FROM schedule_slot WHERE doctor_id=1 AND slot_date=CURDATE() AND start_time='14:00:00');
CALL sp_book(201,@slot,@a);
INSERT INTO consultation (appointment_id, diagnosis_code, consulted_at) VALUES (@a,'D001',NOW()); SET @c:=LAST_INSERT_ID();
INSERT INTO prescription (consultation_id, issued_at) VALUES (@c,NOW()); SET @rx:=LAST_INSERT_ID();
-- medicine 10 first (enough stock), medicine 25 asks for more than the 90 in stock
INSERT INTO prescription_item (prescription_id, medicine_id, quantity) VALUES (@rx,10,2),(@rx,25,200);
SELECT SUM(quantity) AS before_10 FROM medicine_batch WHERE medicine_id=10;
CALL sp_dispense(@rx);
SELECT SUM(quantity) AS after_10 FROM medicine_batch WHERE medicine_id=10;
SELECT COUNT(*) AS dispense_rows, (SELECT status FROM prescription WHERE prescription_id=@rx) status FROM dispense_record WHERE prescription_id=@rx;
-- expired batch must be skipped
UPDATE medicine_batch SET expiry_date='2026-01-01' WHERE medicine_id=25 AND batch_no='B1';
UPDATE prescription_item SET quantity=40 WHERE prescription_id=@rx AND medicine_id=25;
CALL sp_dispense(@rx);
SELECT r.medicine_id,b.batch_no,b.expiry_date,r.quantity FROM dispense_record r JOIN medicine_batch b USING(batch_id) WHERE r.prescription_id=@rx;
CALL sp_dispense(@rx);
