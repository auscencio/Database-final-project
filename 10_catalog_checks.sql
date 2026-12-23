USE hospital_op_db;

-- C1 foreign keys held by the server
SELECT table_name, constraint_name, column_name, referenced_table_name, referenced_column_name
FROM information_schema.key_column_usage
WHERE table_schema = 'hospital_op_db' AND referenced_table_name IS NOT NULL
ORDER BY table_name, constraint_name, ordinal_position;

-- C2 triggers held by the server
SELECT trigger_name, action_timing, event_manipulation, event_object_table
FROM information_schema.triggers
WHERE trigger_schema = 'hospital_op_db'
ORDER BY event_object_table, trigger_name;

-- C3 data consistency: every count should be zero
SELECT
 (SELECT COUNT(*) FROM schedule_slot s WHERE s.booked_count <>
    (SELECT COUNT(*) FROM appointment a WHERE a.slot_id = s.slot_id AND a.status <> 'CANCELLED')) AS wrong_booked_count,
 (SELECT COUNT(*) FROM consultation c JOIN appointment a ON a.appointment_id = c.appointment_id
   WHERE a.status IN ('CANCELLED','NO_SHOW')) AS consultations_not_allowed,
 (SELECT COUNT(*) FROM dispense_record r JOIN medicine_batch b ON b.batch_id = r.batch_id
   WHERE r.medicine_id <> b.medicine_id) AS wrong_batch,
 (SELECT COUNT(*) FROM bill b WHERE b.consultation_fee < 0 OR b.medicine_fee < 0) AS negative_fees;
