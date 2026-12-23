-- Performance experiments. Run once, after 01_hospital_build.sql.
USE hospital_op_db;
DROP TABLE IF EXISTS perf_result;
CREATE TABLE perf_result (
  test_id CHAR(2) NOT NULL, variant VARCHAR(30) NOT NULL,
  runs INT NOT NULL, avg_ms DECIMAL(12,3) NOT NULL,
  PRIMARY KEY (test_id, variant)
);
DROP PROCEDURE IF EXISTS sp_bench;
DELIMITER $$
CREATE PROCEDURE sp_bench(IN p_case VARCHAR(8), IN p_test CHAR(2), IN p_variant VARCHAR(30), IN p_runs INT)
BEGIN
  DECLARE i INT DEFAULT 0;
  DECLARE t0 DATETIME(6);
  DECLARE v DECIMAL(20,2);
  WHILE i <= p_runs DO          -- run 0 warms the cache and is not timed
    IF i = 1 THEN SET t0 = SYSDATE(6); END IF;
    CASE p_case
      WHEN 'PHONE' THEN SELECT COUNT(full_name) INTO v FROM patient WHERE phone = '15007919000';
      WHEN 'FUNC' THEN SELECT SUM(patient_id) INTO v FROM appointment
                        WHERE YEAR(booked_at) = 2026 AND MONTH(booked_at) = 3;
      WHEN 'RANGE' THEN SELECT SUM(patient_id) INTO v FROM appointment
                        WHERE booked_at >= '2026-03-01' AND booked_at < '2026-04-01';
      WHEN 'DATE_ST' THEN SELECT SUM(patient_id) INTO v FROM appointment FORCE INDEX (idx_date_status)
                        WHERE status = 'NO_SHOW' AND booked_at >= '2026-01-01' AND booked_at < '2026-07-01';
      WHEN 'ST_DATE' THEN SELECT SUM(patient_id) INTO v FROM appointment FORCE INDEX (idx_status_date)
                        WHERE status = 'NO_SHOW' AND booked_at >= '2026-01-01' AND booked_at < '2026-07-01';
      WHEN 'REPORT' THEN
        SELECT SUM(x.revenue) INTO v FROM (
          SELECT DATE_FORMAT(c.consulted_at,'%Y-%m') AS ym, d.department_id, SUM(b.total_fee) AS revenue
          FROM bill b
          JOIN consultation c ON c.appointment_id = b.appointment_id
          JOIN appointment a ON a.appointment_id = b.appointment_id
          JOIN schedule_slot s ON s.slot_id = a.slot_id
          JOIN doctor d ON d.doctor_id = s.doctor_id
          GROUP BY ym, d.department_id) x;
      WHEN 'SUMMARY' THEN SELECT SUM(revenue) INTO v FROM monthly_revenue;
    END CASE;
    SET i = i + 1;
  END WHILE;
  REPLACE INTO perf_result
  VALUES (p_test, p_variant, p_runs, ROUND(TIMESTAMPDIFF(MICROSECOND, t0, SYSDATE(6)) / p_runs / 1000, 3));
END$$
DELIMITER ;

-- Test 1: point look-up
CALL sp_bench('PHONE','T1','1 no index',20);
CREATE INDEX idx_patient_phone ON patient(phone);
CALL sp_bench('PHONE','T1','2 index on phone',20);

-- Test 2: function on a column versus a range condition
CALL sp_bench('RANGE','T2','1 no index',10);
CREATE INDEX idx_date_status ON appointment(booked_at, status, patient_id);
CALL sp_bench('FUNC','T2','2 index, YEAR()/MONTH()',10);
CALL sp_bench('RANGE','T2','3 index, range condition',10);

-- Test 3: column order in a composite index
CREATE INDEX idx_status_date ON appointment(status, booked_at, patient_id);
ANALYZE TABLE patient, appointment;
CALL sp_bench('DATE_ST','T3','1 (booked_at, status)',10);
CALL sp_bench('ST_DATE','T3','2 (status, booked_at)',10);

-- Test 4: live aggregate report versus a summary table
DROP TABLE IF EXISTS monthly_revenue;
CREATE TABLE monthly_revenue (
  ym CHAR(7) NOT NULL, department_id INT UNSIGNED NOT NULL, revenue DECIMAL(14,2) NOT NULL,
  PRIMARY KEY (ym, department_id)
);
INSERT INTO monthly_revenue
SELECT DATE_FORMAT(c.consulted_at,'%Y-%m') AS ym, d.department_id, SUM(b.total_fee)
FROM bill b
JOIN consultation c ON c.appointment_id = b.appointment_id
JOIN appointment a ON a.appointment_id = b.appointment_id
JOIN schedule_slot s ON s.slot_id = a.slot_id
JOIN doctor d ON d.doctor_id = s.doctor_id
GROUP BY ym, d.department_id;
CALL sp_bench('REPORT','T4','1 live five-table query',2);
CALL sp_bench('SUMMARY','T4','2 summary table',20);

-- Test 5: what indexes cost when writing (50,000 inserted rows)
DROP TABLE IF EXISTS w_plain, w_indexed;
CREATE TABLE w_plain (id INT UNSIGNED PRIMARY KEY, slot_id INT UNSIGNED, patient_id INT UNSIGNED,
                      status VARCHAR(10), booked_at DATETIME);
CREATE TABLE w_indexed LIKE w_plain;
CREATE INDEX w1 ON w_indexed(booked_at, status, patient_id);
CREATE INDEX w2 ON w_indexed(status, booked_at, patient_id);
CREATE INDEX w3 ON w_indexed(patient_id);
SET @t := SYSDATE(6);
INSERT INTO w_plain SELECT appointment_id, slot_id, patient_id, status, booked_at FROM appointment ORDER BY appointment_id LIMIT 50000;
INSERT INTO perf_result VALUES ('T5','1 primary key only',1, TIMESTAMPDIFF(MICROSECOND,@t,SYSDATE(6))/1000);
SET @t := SYSDATE(6);
INSERT INTO w_indexed SELECT appointment_id, slot_id, patient_id, status, booked_at FROM appointment ORDER BY appointment_id LIMIT 50000;
INSERT INTO perf_result VALUES ('T5','2 three extra indexes',1, TIMESTAMPDIFF(MICROSECOND,@t,SYSDATE(6))/1000);
DROP TABLE w_plain, w_indexed;

SELECT test_id, variant, runs, avg_ms FROM perf_result ORDER BY test_id, variant;
