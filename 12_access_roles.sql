-- Least-privilege accounts. Run once, after 01 and 07. Change the passwords before use.
USE hospital_op_db;

DELIMITER $$
-- Lets a doctor close a visit and raise its bill without UPDATE rights on appointment
CREATE PROCEDURE sp_complete_visit(IN p_appt INT UNSIGNED)
BEGIN
  DECLARE v_status VARCHAR(10);
  DECLARE v_fee DECIMAL(8,2);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  START TRANSACTION;
  SELECT status INTO v_status FROM appointment WHERE appointment_id = p_appt FOR UPDATE;
  IF v_status IS NULL OR v_status <> 'BOOKED' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only a booked appointment can be completed';
  END IF;
  SELECT d.consultation_fee INTO v_fee FROM appointment a
    JOIN schedule_slot s ON s.slot_id = a.slot_id
    JOIN doctor d ON d.doctor_id = s.doctor_id
   WHERE a.appointment_id = p_appt;
  UPDATE appointment SET status = 'COMPLETED' WHERE appointment_id = p_appt;
  INSERT INTO bill (appointment_id, consultation_fee) VALUES (p_appt, v_fee);
  COMMIT;
END$$
DELIMITER ;

CREATE USER 'hosp_reg'@'localhost'    IDENTIFIED BY 'change_me';
CREATE USER 'hosp_doctor'@'localhost' IDENTIFIED BY 'change_me';
CREATE USER 'hosp_pharm'@'localhost'  IDENTIFIED BY 'change_me';

-- Registration desk
GRANT SELECT, INSERT ON hospital_op_db.patient TO 'hosp_reg'@'localhost';
GRANT SELECT ON hospital_op_db.v_doctor_session TO 'hosp_reg'@'localhost';
GRANT EXECUTE ON PROCEDURE hospital_op_db.sp_book   TO 'hosp_reg'@'localhost';
GRANT EXECUTE ON PROCEDURE hospital_op_db.sp_cancel TO 'hosp_reg'@'localhost';

-- Doctor
GRANT SELECT ON hospital_op_db.patient     TO 'hosp_doctor'@'localhost';
GRANT SELECT ON hospital_op_db.appointment TO 'hosp_doctor'@'localhost';
GRANT SELECT ON hospital_op_db.diagnosis   TO 'hosp_doctor'@'localhost';
GRANT SELECT ON hospital_op_db.medicine    TO 'hosp_doctor'@'localhost';
GRANT SELECT, INSERT ON hospital_op_db.consultation TO 'hosp_doctor'@'localhost';
GRANT SELECT, INSERT (consultation_id, issued_at) ON hospital_op_db.prescription TO 'hosp_doctor'@'localhost';
-- no INSERT right on unit_price: the trigger always copies the list price
GRANT SELECT, INSERT (prescription_id, medicine_id, quantity) ON hospital_op_db.prescription_item TO 'hosp_doctor'@'localhost';
GRANT EXECUTE ON PROCEDURE hospital_op_db.sp_complete_visit TO 'hosp_doctor'@'localhost';

-- Pharmacist
GRANT SELECT ON hospital_op_db.prescription      TO 'hosp_pharm'@'localhost';
GRANT SELECT ON hospital_op_db.prescription_item TO 'hosp_pharm'@'localhost';
GRANT SELECT ON hospital_op_db.v_low_stock       TO 'hosp_pharm'@'localhost';
GRANT EXECUTE ON PROCEDURE hospital_op_db.sp_dispense TO 'hosp_pharm'@'localhost';
