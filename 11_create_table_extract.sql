-- Extract of 01_hospital_build.sql (for reading only; the table already exists)
CREATE TABLE schedule_slot (
  slot_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  doctor_id INT UNSIGNED NOT NULL,
  slot_date DATE NOT NULL,
  start_time TIME NOT NULL,
  capacity SMALLINT UNSIGNED NOT NULL,
  booked_count SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_doctor_session (doctor_id, slot_date, start_time),
  CONSTRAINT chk_capacity CHECK (booked_count <= capacity),
  FOREIGN KEY (doctor_id) REFERENCES doctor(doctor_id)
);

CREATE TABLE appointment (
  appointment_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slot_id INT UNSIGNED NOT NULL,
  patient_id INT UNSIGNED NOT NULL,
  queue_no SMALLINT UNSIGNED NOT NULL,
  status ENUM('BOOKED','COMPLETED','CANCELLED','NO_SHOW') NOT NULL DEFAULT 'BOOKED',
  booked_at DATETIME NOT NULL,
  -- NULL for cancelled rows, so a patient may book again after cancelling
  active_flag TINYINT GENERATED ALWAYS AS (IF(status = 'CANCELLED', NULL, 1)) STORED,
  UNIQUE KEY uq_one_active_booking (slot_id, patient_id, active_flag),
  UNIQUE KEY uq_queue (slot_id, queue_no),
  FOREIGN KEY (slot_id) REFERENCES schedule_slot(slot_id),
  FOREIGN KEY (patient_id) REFERENCES patient(patient_id)
);
