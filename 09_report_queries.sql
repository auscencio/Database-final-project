USE hospital_op_db;

-- Q1 insert a row and read it back (rolled back, so no data is kept)
START TRANSACTION;
INSERT INTO patient (full_name, gender, birth_date, phone, registered_on)
VALUES ('Test Patient', 'F', '2001-05-14', '13900000000', CURDATE());
SELECT * FROM patient WHERE patient_id = LAST_INSERT_ID();
ROLLBACK;

-- Q2 join six tables: the appointments made by the demonstration script
SELECT a.appointment_id, p.full_name AS patient, d.full_name AS doctor, dp.department_name,
       s.slot_date, a.queue_no, a.status, b.total_fee
FROM appointment a
JOIN patient p        ON p.patient_id = a.patient_id
JOIN schedule_slot s  ON s.slot_id = a.slot_id
JOIN doctor d         ON d.doctor_id = s.doctor_id
JOIN department dp    ON dp.department_id = d.department_id
LEFT JOIN bill b      ON b.appointment_id = a.appointment_id
WHERE a.appointment_id > 251640
ORDER BY a.appointment_id;

-- Q3 grouping: the six departments with the highest billed amount in November 2026
SELECT dp.department_name, COUNT(*) AS bills, SUM(b.total_fee) AS billed_amount
FROM bill b
JOIN appointment a    ON a.appointment_id = b.appointment_id
JOIN schedule_slot s  ON s.slot_id = a.slot_id
JOIN doctor d         ON d.doctor_id = s.doctor_id
JOIN department dp    ON dp.department_id = d.department_id
WHERE s.slot_date >= '2026-11-01' AND s.slot_date < '2026-12-01'
GROUP BY dp.department_id, dp.department_name
ORDER BY billed_amount DESC
LIMIT 6;
