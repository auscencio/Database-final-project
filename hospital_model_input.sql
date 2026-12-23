-- Input for the Workbench EER model: the 14 business tables with their keys.
-- CHECK clauses and generated expressions are left out (the model draws keys and columns).
CREATE SCHEMA IF NOT EXISTS hospital_op_db;
USE hospital_op_db;

CREATE TABLE department (
  department_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  department_name VARCHAR(60) NOT NULL UNIQUE,
  floor_no TINYINT UNSIGNED NOT NULL
) ENGINE=InnoDB;

CREATE TABLE doctor (
  doctor_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  department_id INT UNSIGNED NOT NULL,
  full_name VARCHAR(80) NOT NULL,
  title ENUM('Resident','Attending','Associate Chief','Chief') NOT NULL,
  consultation_fee DECIMAL(8,2) NOT NULL,
  FOREIGN KEY (department_id) REFERENCES department(department_id)
) ENGINE=InnoDB;

CREATE TABLE patient (
  patient_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(80) NOT NULL,
  gender ENUM('F','M') NOT NULL,
  birth_date DATE NOT NULL,
  phone VARCHAR(20) NOT NULL,
  registered_on DATE NOT NULL
) ENGINE=InnoDB;

CREATE TABLE schedule_slot (
  slot_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  doctor_id INT UNSIGNED NOT NULL,
  slot_date DATE NOT NULL,
  start_time TIME NOT NULL,
  capacity SMALLINT UNSIGNED NOT NULL,
  booked_count SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_doctor_session (doctor_id, slot_date, start_time),
  FOREIGN KEY (doctor_id) REFERENCES doctor(doctor_id)
) ENGINE=InnoDB;

CREATE TABLE appointment (
  appointment_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slot_id INT UNSIGNED NOT NULL,
  patient_id INT UNSIGNED NOT NULL,
  queue_no SMALLINT UNSIGNED NOT NULL,
  status ENUM('BOOKED','COMPLETED','CANCELLED','NO_SHOW') NOT NULL DEFAULT 'BOOKED',
  booked_at DATETIME NOT NULL,
  active_flag TINYINT,
  UNIQUE KEY uq_one_active_booking (slot_id, patient_id, active_flag),
  UNIQUE KEY uq_queue (slot_id, queue_no),
  FOREIGN KEY (slot_id) REFERENCES schedule_slot(slot_id),
  FOREIGN KEY (patient_id) REFERENCES patient(patient_id)
) ENGINE=InnoDB;

CREATE TABLE diagnosis (
  diagnosis_code CHAR(4) PRIMARY KEY,
  description VARCHAR(100) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE consultation (
  consultation_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL UNIQUE,
  diagnosis_code CHAR(4) NOT NULL,
  consulted_at DATETIME NOT NULL,
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id),
  FOREIGN KEY (diagnosis_code) REFERENCES diagnosis(diagnosis_code)
) ENGINE=InnoDB;

CREATE TABLE medicine (
  medicine_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  medicine_name VARCHAR(80) NOT NULL UNIQUE,
  unit VARCHAR(20) NOT NULL,
  unit_price DECIMAL(8,2) NOT NULL,
  reorder_level INT UNSIGNED NOT NULL
) ENGINE=InnoDB;

CREATE TABLE medicine_batch (
  batch_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  medicine_id INT UNSIGNED NOT NULL,
  batch_no VARCHAR(20) NOT NULL,
  expiry_date DATE NOT NULL,
  quantity INT NOT NULL,
  UNIQUE KEY uq_batch (medicine_id, batch_no),
  FOREIGN KEY (medicine_id) REFERENCES medicine(medicine_id),
  UNIQUE KEY uq_batch_medicine (batch_id, medicine_id)
) ENGINE=InnoDB;

CREATE TABLE prescription (
  prescription_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  consultation_id INT UNSIGNED NOT NULL UNIQUE,
  status ENUM('ISSUED','DISPENSED') NOT NULL DEFAULT 'ISSUED',
  issued_at DATETIME NOT NULL,
  FOREIGN KEY (consultation_id) REFERENCES consultation(consultation_id)
) ENGINE=InnoDB;

CREATE TABLE prescription_item (
  prescription_id INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL,
  unit_price DECIMAL(8,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (prescription_id, medicine_id),
  FOREIGN KEY (prescription_id) REFERENCES prescription(prescription_id),
  FOREIGN KEY (medicine_id) REFERENCES medicine(medicine_id)
) ENGINE=InnoDB;

CREATE TABLE dispense_record (
  dispense_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  prescription_id INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  batch_id INT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL,
  dispensed_at DATETIME NOT NULL,
  FOREIGN KEY (prescription_id, medicine_id) REFERENCES prescription_item(prescription_id, medicine_id),
  FOREIGN KEY (batch_id) REFERENCES medicine_batch(batch_id),
  CONSTRAINT fk_dispense_batch_medicine FOREIGN KEY (batch_id, medicine_id) REFERENCES medicine_batch (batch_id, medicine_id)
) ENGINE=InnoDB;

CREATE TABLE bill (
  bill_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL UNIQUE,
  consultation_fee DECIMAL(10,2) NOT NULL,
  medicine_fee DECIMAL(10,2) NOT NULL DEFAULT 0,
  total_fee DECIMAL(10,2),
  status ENUM('UNPAID','PAID') NOT NULL DEFAULT 'UNPAID',
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id)
) ENGINE=InnoDB;

CREATE TABLE appointment_log (
  log_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id INT UNSIGNED NOT NULL,
  old_status VARCHAR(10) NOT NULL,
  new_status VARCHAR(10) NOT NULL,
  changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (appointment_id) REFERENCES appointment(appointment_id)
) ENGINE=InnoDB;
