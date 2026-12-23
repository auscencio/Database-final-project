-- Run after 02_hospital_performance.sql, one statement at a time (Ctrl+Enter)
USE hospital_op_db;
EXPLAIN SELECT SUM(patient_id) FROM appointment WHERE YEAR(booked_at) = 2026 AND MONTH(booked_at) = 3;
EXPLAIN SELECT SUM(patient_id) FROM appointment WHERE booked_at >= '2026-03-01' AND booked_at < '2026-04-01';
SHOW TABLES;
DESCRIBE appointment;
