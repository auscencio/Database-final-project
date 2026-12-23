USE hospital_op_db;
-- Q4 attendance by department, sessions held in November 2026
SELECT dp.department_name,
       SUM(a.status = 'COMPLETED') AS completed,
       SUM(a.status = 'NO_SHOW')   AS no_show,
       ROUND(100 * SUM(a.status = 'NO_SHOW') / SUM(a.status <> 'CANCELLED'), 1) AS no_show_pct
FROM appointment a
JOIN schedule_slot s ON s.slot_id = a.slot_id
JOIN doctor d        ON d.doctor_id = s.doctor_id
JOIN department dp   ON dp.department_id = d.department_id
WHERE s.slot_date >= '2026-11-01' AND s.slot_date < '2026-12-01'
GROUP BY dp.department_id, dp.department_name
ORDER BY no_show_pct DESC LIMIT 5;

-- Q5 stock that expires within 120 days of a fixed date
SELECT COUNT(*) AS batches, COUNT(DISTINCT b.medicine_id) AS medicines,
       SUM(b.quantity) AS units, SUM(b.quantity * m.unit_price) AS list_value
FROM medicine_batch b JOIN medicine m ON m.medicine_id = b.medicine_id
WHERE b.quantity > 0 AND b.expiry_date > '2026-12-23'
  AND b.expiry_date <= '2026-12-23' + INTERVAL 120 DAY;
