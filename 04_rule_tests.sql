-- Each statement below is MEANT TO FAIL. Run them one at a time (Ctrl+Enter).
USE hospital_op_db;
CALL sp_book(101, (SELECT slot_id FROM schedule_slot WHERE doctor_id=1 AND slot_date=CURDATE() AND start_time='14:00:00'), @x);
CALL sp_book(101, 1, @x);
UPDATE schedule_slot SET booked_count = capacity + 1 WHERE slot_id = 1;
UPDATE medicine_batch SET quantity = quantity - 100000 WHERE batch_id = 1;
CALL sp_cancel(1);
