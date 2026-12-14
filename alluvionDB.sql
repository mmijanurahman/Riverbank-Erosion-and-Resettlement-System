-- ==========================================
-- DATABASE INITIALIZATION
-- ==========================================

-- Drops existing AlluvionDB if present and creates a fresh database context
USE master;
GO
IF DB_ID('AlluvionDB') IS NOT NULL
BEGIN
    ALTER DATABASE AlluvionDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AlluvionDB;
END;
GO
CREATE DATABASE AlluvionDB;
GO
USE AlluvionDB;
GO

-- ==========================================
-- SCHEMA & CONSTRAINTS
-- ==========================================

-- Creates administrative division table
CREATE TABLE DIVISIONS (
    division_id INT PRIMARY KEY,
    division_name VARCHAR(100) NOT NULL
);

-- Creates district table linked to divisions
CREATE TABLE DISTRICTS (
    district_id INT PRIMARY KEY,
    district_name VARCHAR(100) NOT NULL,
    division_id INT NOT NULL,
    FOREIGN KEY (division_id) REFERENCES DIVISIONS(division_id)
);

-- Creates mouza table linked to districts
CREATE TABLE MOUZAS (
    mouza_id INT PRIMARY KEY,
    upazila_name VARCHAR(100) NOT NULL,
    mouza_name VARCHAR(120) NOT NULL,
    jl_no VARCHAR(50),
    district_id INT NOT NULL,
    FOREIGN KEY (district_id) REFERENCES DISTRICTS(district_id)
);

-- Creates river table for erosion tracking
CREATE TABLE RIVERS (
    river_id INT PRIMARY KEY,
    river_name VARCHAR(120) NOT NULL,
    basin_name VARCHAR(120),
    category VARCHAR(50)
);

-- Creates field officers table linked to districts
CREATE TABLE FIELD_OFFICERS (
    officer_id INT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    designation VARCHAR(100),
    department VARCHAR(100),
    contact_phone VARCHAR(25),
    is_active BIT NOT NULL DEFAULT 1,
    district_id INT NOT NULL,
    FOREIGN KEY (district_id) REFERENCES DISTRICTS(district_id)
);

-- Creates land parcels table linked to mouzas
CREATE TABLE LAND_PARCELS (
    parcel_id INT PRIMARY KEY,
    dag_no VARCHAR(50) NOT NULL,
    khatian_no VARCHAR(50),
    area_acres DECIMAL(10, 4) NOT NULL CHECK (area_acres > 0),
    land_type VARCHAR(60),
    erosion_status VARCHAR(50),
    mouza_id INT NOT NULL,
    FOREIGN KEY (mouza_id) REFERENCES MOUZAS(mouza_id)
);

-- Creates erosion events table linked to parcels, rivers, and verifying officers
CREATE TABLE EROSION_EVENTS (
    event_id INT PRIMARY KEY,
    event_date DATE NOT NULL,
    area_lost_acres DECIMAL(10, 4) NOT NULL CHECK (area_lost_acres > 0),
    severity VARCHAR(50),
    parcel_id INT NOT NULL,
    river_id INT NOT NULL,
    verified_by INT,
    FOREIGN KEY (parcel_id) REFERENCES LAND_PARCELS(parcel_id),
    FOREIGN KEY (river_id) REFERENCES RIVERS(river_id),
    FOREIGN KEY (verified_by) REFERENCES FIELD_OFFICERS(officer_id)
);

-- Creates affected households table linked to mouzas
CREATE TABLE HOUSEHOLDS (
    household_id INT PRIMARY KEY,
    household_code VARCHAR(50) NOT NULL UNIQUE,
    head_name VARCHAR(150) NOT NULL,
    head_nid VARCHAR(30),
    contact_phone VARCHAR(25),
    status VARCHAR(40),
    registration_date DATE,
    vulnerability_score INT CHECK (vulnerability_score IS NULL OR (vulnerability_score >= 0 AND vulnerability_score <= 100)),
    poverty_category VARCHAR(60),
    priority_level VARCHAR(40),
    female_headed BIT NOT NULL DEFAULT 0,
    has_disabled_member BIT NOT NULL DEFAULT 0,
    elderly_headed BIT NOT NULL DEFAULT 0,
    dependents_count INT NOT NULL DEFAULT 0 CHECK (dependents_count >= 0),
    mouza_id INT NOT NULL,
    FOREIGN KEY (mouza_id) REFERENCES MOUZAS(mouza_id)
);

-- Creates household members table linked to households
CREATE TABLE PERSONS (
    person_id INT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    nid_number VARCHAR(30),
    date_of_birth DATE,
    gender CHAR(1) CHECK (gender IS NULL OR gender IN ('M', 'F', 'O')),
    relation_to_head VARCHAR(60),
    occupation VARCHAR(100),
    is_disabled BIT NOT NULL DEFAULT 0,
    household_id INT NOT NULL,
    FOREIGN KEY (household_id) REFERENCES HOUSEHOLDS(household_id)
);

-- Creates land ownerships table linking parcels and households
CREATE TABLE LAND_OWNERSHIPS (
    ownership_id INT PRIMARY KEY,
    owned_share DECIMAL(8, 4) NOT NULL CHECK (owned_share > 0 AND owned_share <= 1),
    deed_number VARCHAR(80),
    deed_date DATE,
    mutation_status VARCHAR(50),
    parcel_id INT NOT NULL,
    household_id INT NOT NULL,
    FOREIGN KEY (parcel_id) REFERENCES LAND_PARCELS(parcel_id),
    FOREIGN KEY (household_id) REFERENCES HOUSEHOLDS(household_id)
);

-- Creates resettlement sites table linked to mouzas
CREATE TABLE RESETTLEMENT_SITES (
    site_id INT PRIMARY KEY,
    site_name VARCHAR(150) NOT NULL,
    total_plots INT NOT NULL DEFAULT 0 CHECK (total_plots >= 0),
    available_plots INT NOT NULL DEFAULT 0 CHECK (available_plots >= 0),
    status VARCHAR(40),
    established_date DATE,
    mouza_id INT NOT NULL,
    FOREIGN KEY (mouza_id) REFERENCES MOUZAS(mouza_id),
    CHECK (available_plots <= total_plots)
);

-- Creates resettlement plots table linked to resettlement sites
CREATE TABLE RESETTLEMENT_PLOTS (
    plot_id INT PRIMARY KEY,
    plot_number VARCHAR(50) NOT NULL,
    area_acres DECIMAL(10, 4) NOT NULL CHECK (area_acres > 0),
    plot_type VARCHAR(60),
    status VARCHAR(40),
    site_id INT NOT NULL,
    FOREIGN KEY (site_id) REFERENCES RESETTLEMENT_SITES(site_id)
);

-- Creates compensation claims table linked to households, erosion events, and officers
CREATE TABLE CLAIMS (
    claim_id INT PRIMARY KEY,
    claimed_amount DECIMAL(14, 2) NOT NULL CHECK (claimed_amount >= 0),
    approved_amount DECIMAL(14, 2) CHECK (approved_amount IS NULL OR approved_amount >= 0),
    status VARCHAR(40) NOT NULL,
    submitted_date DATE NOT NULL,
    approved_date DATE,
    payment_mode VARCHAR(50),
    household_id INT NOT NULL,
    event_id INT NOT NULL,
    reviewed_by INT,
    FOREIGN KEY (household_id) REFERENCES HOUSEHOLDS(household_id),
    FOREIGN KEY (event_id) REFERENCES EROSION_EVENTS(event_id),
    FOREIGN KEY (reviewed_by) REFERENCES FIELD_OFFICERS(officer_id),
    CHECK (approved_date IS NULL OR approved_date >= submitted_date)
);

-- Creates compensation and plot allocations table
CREATE TABLE ALLOCATIONS (
    allocation_id INT PRIMARY KEY,
    allocation_date DATE NOT NULL,
    allocation_type VARCHAR(60) NOT NULL,
    compensation_amount DECIMAL(14, 2) NOT NULL DEFAULT 0.00 CHECK (compensation_amount >= 0),
    payment_status VARCHAR(40),
    payment_date DATE,
    plot_id INT NULL,
    household_id INT NOT NULL,
    approved_by INT,
    FOREIGN KEY (plot_id) REFERENCES RESETTLEMENT_PLOTS(plot_id),
    FOREIGN KEY (household_id) REFERENCES HOUSEHOLDS(household_id),
    FOREIGN KEY (approved_by) REFERENCES FIELD_OFFICERS(officer_id),
    CHECK (payment_date IS NULL OR payment_date >= allocation_date)
);

-- Creates filtered unique index allowing multiple NULL plot_ids while keeping non-NULL plot_ids unique
CREATE UNIQUE NONCLUSTERED INDEX UQ_ALLOCATIONS_plot_id_not_null
ON ALLOCATIONS (plot_id)
WHERE plot_id IS NOT NULL;

-- Creates household grievances table linked to households and assigned officers
CREATE TABLE GRIEVANCES (
    grievance_id INT PRIMARY KEY,
    grievance_type VARCHAR(80) NOT NULL,
    description VARCHAR(MAX) NOT NULL,
    submitted_date DATE NOT NULL,
    resolved_date DATE,
    status VARCHAR(40) NOT NULL,
    escalation_level VARCHAR(40),
    resolution_notes VARCHAR(MAX),
    household_id INT NOT NULL,
    assigned_to INT,
    FOREIGN KEY (household_id) REFERENCES HOUSEHOLDS(household_id),
    FOREIGN KEY (assigned_to) REFERENCES FIELD_OFFICERS(officer_id),
    CHECK (resolved_date IS NULL OR resolved_date >= submitted_date)
);
GO

-- Check how many tables are created in database
SELECT 
    name AS TableName,
    create_date,
    modify_date
FROM sys.tables
ORDER BY modify_date;
GO

-- ==========================================
-- SEED DATA
-- ==========================================

-- Inserts divisions seed records
INSERT INTO DIVISIONS (division_id, division_name) VALUES
(1, 'Dhaka'),
(2, 'Chattogram'),
(3, 'Rajshahi'),
(4, 'Khulna'),
(5, 'Barishal'),
(6, 'Sylhet'),
(7, 'Rangpur'),
(8, 'Mymensingh');

-- Inserts districts seed records
INSERT INTO DISTRICTS (district_id, district_name, division_id) VALUES
(1, 'Sirajganj', 3),
(2, 'Kurigram', 7),
(3, 'Gaibandha', 7),
(4, 'Jamalpur', 8),
(5, 'Faridpur', 1),
(6, 'Shariatpur', 1),
(7, 'Bhola', 5),
(8, 'Chandpur', 2),
(9, 'Kushtia', 4),
(10, 'Sunamganj', 6);

-- Inserts mouzas seed records
INSERT INTO MOUZAS (mouza_id, upazila_name, mouza_name, jl_no, district_id) VALUES
(1, 'Kazipur', 'Khudbandi', 'JL-14', 1),
(2, 'Chauhali', 'Sthal', 'JL-08', 1),
(3, 'Chilmari', 'Raniganj', 'JL-21', 2),
(4, 'Sundarganj', 'Tarapur', 'JL-05', 3),
(5, 'Islampur', 'Belgacha', 'JL-11', 4),
(6, 'Sadarpur', 'Char Nasirpur', 'JL-03', 5),
(7, 'Naria', 'Kedarpur', 'JL-27', 6),
(8, 'Lalmohan', 'Badarpur', 'JL-16', 7),
(9, 'Matlab Uttar', 'Mohanpur', 'JL-09', 8),
(10, 'Bheramara', 'Rayta', 'JL-01', 9);

-- Inserts rivers seed records
INSERT INTO RIVERS (river_id, river_name, basin_name, category) VALUES
(1, 'Jamuna', 'Brahmaputra-Jamuna', 'Perennial'),
(2, 'Padma', 'Ganges-Padma', 'Perennial'),
(3, 'Meghna', 'Meghna', 'Perennial'),
(4, 'Teesta', 'Brahmaputra-Jamuna', 'Transboundary'),
(5, 'Brahmaputra', 'Brahmaputra-Jamuna', 'Perennial'),
(6, 'Dharla', 'Brahmaputra-Jamuna', 'Transboundary'),
(7, 'Ghagat', 'Brahmaputra-Jamuna', 'Seasonal'),
(8, 'Arial Khan', 'Ganges-Padma', 'Perennial'),
(9, 'Madhumati', 'Ganges-Padma', 'Perennial'),
(10, 'Surma', 'Meghna', 'Transboundary');

-- Inserts field officers seed records
INSERT INTO FIELD_OFFICERS (officer_id, full_name, designation, department, contact_phone, is_active, district_id) VALUES
(1, 'Md. Rafiqul Islam', 'Upazila Project Officer', 'Disaster Management', '01711000101', 1, 1),
(2, 'Farhana Akter', 'Assistant Commissioner Land', 'Land Administration', '01711000102', 1, 2),
(3, 'Tanvir Ahmed', 'Sub-Divisional Engineer', 'Water Development Board', '01711000103', 1, 3),
(4, 'Nusrat Jahan', 'Upazila Nirbahi Officer', 'Public Administration', '01711000104', 1, 4),
(5, 'Kamrul Hasan', 'Surveyor', 'Land Records', '01711000105', 1, 5),
(6, 'Mahmuda Begum', 'Field Coordinator', 'Resettlement Cell', '01711000106', 1, 6),
(7, 'Sajjad Hossain', 'Executive Engineer', 'Water Development Board', '01711000107', 1, 7),
(8, 'Sharmin Sultana', 'Relief Officer', 'Disaster Management', '01711000108', 1, 8),
(9, 'Mehedi Hasan', 'Kanungo', 'Land Administration', '01711000109', 1, 9),
(10, 'Anisur Rahman', 'District Relief Officer', 'Disaster Management', '01711000110', 0, 10);

-- Inserts land parcels seed records
INSERT INTO LAND_PARCELS (parcel_id, dag_no, khatian_no, area_acres, land_type, erosion_status, mouza_id) VALUES
(1, '102', '45', 1.2500, 'Agricultural', 'Eroded', 1),
(2, '105', '45', 0.8500, 'Homestead', 'Partially Eroded', 1),
(3, '214', '88', 1.6000, 'Agricultural', 'Eroded', 2),
(4, '78', '19', 0.9200, 'Char Land', 'Eroded', 3),
(5, '309', '64', 1.1000, 'Agricultural', 'At Risk', 4),
(6, '54', '12', 0.7500, 'Homestead', 'Eroded', 5),
(7, '412', '103', 1.4000, 'Agricultural', 'Partially Eroded', 6),
(8, '188', '57', 0.6500, 'Homestead', 'Eroded', 7),
(9, '95', '31', 1.0500, 'Agricultural', 'Eroded', 8),
(10, '418', '92', 1.3000, 'Agricultural', 'Partially Eroded', 10);

-- Inserts erosion events seed records
INSERT INTO EROSION_EVENTS (event_id, event_date, area_lost_acres, severity, parcel_id, river_id, verified_by) VALUES
(1, '2025-07-14', 1.2500, 'Severe', 1, 1, 1),
(2, '2025-07-22', 0.4500, 'Moderate', 2, 1, 1),
(3, '2025-08-03', 1.6000, 'Severe', 3, 1, 1),
(4, '2025-07-19', 0.9200, 'Severe', 4, 5, 2),
(5, '2025-08-11', 0.3000, 'Low', 5, 4, 3),
(6, '2025-07-29', 0.7500, 'High', 6, 1, 4),
(7, '2025-08-15', 0.8000, 'Moderate', 7, 2, 5),
(8, '2025-08-21', 0.6500, 'High', 8, 2, 6),
(9, '2025-09-02', 1.0500, 'Severe', 9, 3, 7),
(10, '2025-09-10', 0.7000, 'Moderate', 10, 2, 9);

-- Inserts households seed records
INSERT INTO HOUSEHOLDS (household_id, household_code, head_name, head_nid, contact_phone, status, registration_date, vulnerability_score, poverty_category, priority_level, female_headed, has_disabled_member, elderly_headed, dependents_count, mouza_id) VALUES
(1, 'HH-SRJ-001', 'Abdul Karim', '19801234567890001', '01811000201', 'Verified', '2025-08-01', 88, 'Extreme Poor', 'High', 0, 1, 0, 4, 1),
(2, 'HH-SRJ-002', 'Rokeya Begum', '19851234567890002', '01811000202', 'Verified', '2025-08-02', 92, 'Extreme Poor', 'High', 1, 0, 1, 3, 1),
(3, 'HH-SRJ-003', 'Mizanur Rahman', '19781234567890003', '01811000203', 'Verified', '2025-08-03', 74, 'Moderate Poor', 'Medium', 0, 0, 0, 3, 2),
(4, 'HH-KRM-004', 'Sufia Khatun', '19821234567890004', '01811000204', 'Verified', '2025-08-05', 90, 'Extreme Poor', 'High', 1, 1, 0, 5, 3),
(5, 'HH-GBD-005', 'Habibur Rahman', '19751234567890005', '01811000205', 'Pending', '2025-08-07', 65, 'Moderate Poor', 'Medium', 0, 0, 1, 2, 4),
(6, 'HH-JML-006', 'Nurul Islam', '19881234567890006', '01811000206', 'Verified', '2025-08-09', 81, 'Extreme Poor', 'High', 0, 0, 0, 4, 5),
(7, 'HH-FRP-007', 'Hasina Begum', '19841234567890007', '01811000207', 'Verified', '2025-08-12', 78, 'Moderate Poor', 'Medium', 1, 0, 0, 3, 6),
(8, 'HH-SHP-008', 'Mokbul Hossain', '19721234567890008', '01811000208', 'Verified', '2025-08-14', 85, 'Extreme Poor', 'High', 0, 1, 1, 2, 7),
(9, 'HH-BHL-009', 'Salma Akter', '19901234567890009', '01811000209', 'Verified', '2025-08-16', 70, 'Moderate Poor', 'Medium', 1, 0, 0, 3, 8),
(10, 'HH-KUS-010', 'Jahangir Alam', '19811234567890010', '01811000210', 'Verified', '2025-08-18', 86, 'Extreme Poor', 'High', 0, 0, 0, 5, 10);

-- Inserts persons seed records
INSERT INTO PERSONS (person_id, full_name, nid_number, date_of_birth, gender, relation_to_head, occupation, is_disabled, household_id) VALUES
(1, 'Abdul Karim', '19801234567890001', '1980-05-12', 'M', 'Self', 'Farmer', 0, 1),
(2, 'Amena Khatun', '19861234567890011', '1986-09-20', 'F', 'Spouse', 'Homemaker', 0, 1),
(3, 'Sabbir Karim', '20101234567890012', '2010-03-15', 'M', 'Son', 'Student', 1, 1),
(4, 'Rokeya Begum', '19851234567890002', '1985-11-04', 'F', 'Self', 'Day Laborer', 0, 2),
(5, 'Mizanur Rahman', '19781234567890003', '1978-02-18', 'M', 'Self', 'Farmer', 0, 3),
(6, 'Sufia Khatun', '19821234567890004', '1982-07-25', 'F', 'Self', 'Weaver', 0, 4),
(7, 'Rashedul Islam', '20081234567890013', '2008-12-01', 'M', 'Son', 'Student', 1, 4),
(8, 'Habibur Rahman', '19751234567890005', '1975-06-10', 'M', 'Self', 'Boatman', 0, 5),
(9, 'Nurul Islam', '19881234567890006', '1988-01-30', 'M', 'Self', 'Farmer', 0, 6),
(10, 'Mokbul Hossain', '19721234567890008', '1972-04-08', 'M', 'Self', 'Farmer', 1, 8);

-- Inserts land ownerships seed records
INSERT INTO LAND_OWNERSHIPS (ownership_id, owned_share, deed_number, deed_date, mutation_status, parcel_id, household_id) VALUES
(1, 1.0000, 'DEED-1001-2018', '2018-04-12', 'Mutated', 1, 1),
(2, 0.5000, 'DEED-1002-2019', '2019-06-22', 'Mutated', 2, 1),
(3, 0.5000, 'DEED-1003-2019', '2019-06-22', 'Pending', 2, 2),
(4, 1.0000, 'DEED-1004-2017', '2017-02-10', 'Mutated', 3, 3),
(5, 1.0000, 'DEED-1005-2020', '2020-09-05', 'Mutated', 4, 4),
(6, 1.0000, 'DEED-1006-2016', '2016-11-19', 'Mutated', 5, 5),
(7, 1.0000, 'DEED-1007-2021', '2021-01-14', 'Mutated', 6, 6),
(8, 1.0000, 'DEED-1008-2015', '2015-08-28', 'Mutated', 7, 7),
(9, 1.0000, 'DEED-1009-2018', '2018-12-03', 'Mutated', 8, 8),
(10, 1.0000, 'DEED-1010-2020', '2020-05-17', 'Pending', 9, 9);

-- Inserts resettlement sites seed records
INSERT INTO RESETTLEMENT_SITES (site_id, site_name, total_plots, available_plots, status, established_date, mouza_id) VALUES
(1, 'Khudbandi Ashrayan Site', 40, 12, 'Active', '2023-03-15', 1),
(2, 'Sthal Resettlement Cluster', 30, 8, 'Active', '2023-06-10', 2),
(3, 'Raniganj Char Shelter Site', 50, 15, 'Active', '2022-11-20', 3),
(4, 'Tarapur Shelter Village', 35, 10, 'Active', '2023-09-01', 4),
(5, 'Belgacha Housing Site', 20, 5, 'Active', '2024-02-18', 5),
(6, 'Char Nasirpur Resettlement Site', 45, 14, 'Active', '2022-08-25', 6),
(7, 'Kedarpur Safe Zone', 30, 9, 'Active', '2023-12-05', 7),
(8, 'Badarpur Shelter Site', 60, 20, 'Active', '2022-05-14', 8),
(9, 'Mohanpur Riverbank Cluster', 25, 7, 'Active', '2024-04-02', 9),
(10, 'Rayta Padma Resettlement Zone', 30, 11, 'Active', '2024-01-12', 10);

-- Inserts resettlement plots seed records
INSERT INTO RESETTLEMENT_PLOTS (plot_id, plot_number, area_acres, plot_type, status, site_id) VALUES
(1, 'PLT-01', 0.0500, 'Residential', 'Allocated', 1),
(2, 'PLT-02', 0.0500, 'Residential', 'Allocated', 1),
(3, 'PLT-03', 0.0500, 'Residential', 'Available', 1),
(4, 'PLT-04', 0.0600, 'Residential', 'Allocated', 2),
(5, 'PLT-05', 0.0500, 'Residential', 'Allocated', 3),
(6, 'PLT-06', 0.0500, 'Residential', 'Available', 3),
(7, 'PLT-07', 0.0500, 'Residential', 'Allocated', 5),
(8, 'PLT-08', 0.0600, 'Residential', 'Allocated', 6),
(9, 'PLT-09', 0.0500, 'Residential', 'Allocated', 7),
(10, 'PLT-10', 0.0500, 'Residential', 'Allocated', 8);

-- Inserts claims seed records
INSERT INTO CLAIMS (claim_id, claimed_amount, approved_amount, status, submitted_date, approved_date, payment_mode, household_id, event_id, reviewed_by) VALUES
(1, 250000.00, 220000.00, 'Approved', '2025-08-04', '2025-08-20', 'Bank Transfer', 1, 1, 1),
(2, 120000.00, 100000.00, 'Approved', '2025-08-06', '2025-08-22', 'Mobile Banking', 2, 2, 1),
(3, 300000.00, 260000.00, 'Approved', '2025-08-10', '2025-08-28', 'Bank Transfer', 3, 3, 1),
(4, 180000.00, 150000.00, 'Approved', '2025-08-12', '2025-08-30', 'Mobile Banking', 4, 4, 2),
(5, 90000.00, NULL, 'Pending', '2025-08-18', NULL, 'Bank Transfer', 5, 5, 3),
(6, 160000.00, 140000.00, 'Approved', '2025-08-20', '2025-09-05', 'Bank Transfer', 6, 6, 4),
(7, 150000.00, 125000.00, 'Approved', '2025-08-25', '2025-09-08', 'Mobile Banking', 7, 7, 5),
(8, 140000.00, 130000.00, 'Approved', '2025-08-27', '2025-09-12', 'Bank Transfer', 8, 8, 6),
(9, 210000.00, 185000.00, 'Approved', '2025-09-05', '2025-09-18', 'Bank Transfer', 9, 9, 7),
(10, 135000.00, 110000.00, 'Approved', '2025-09-12', '2025-09-25', 'Mobile Banking', 10, 10, 9);

-- Inserts allocations seed records
INSERT INTO ALLOCATIONS (allocation_id, allocation_date, allocation_type, compensation_amount, payment_status, payment_date, plot_id, household_id, approved_by) VALUES
(1, '2025-08-25', 'Plot and Cash', 100000.00, 'Paid', '2025-08-27', 1, 1, 1),
(2, '2025-08-26', 'Plot and Cash', 100000.00, 'Paid', '2025-08-29', 2, 2, 1),
(3, '2025-09-01', 'Cash Only', 260000.00, 'Paid', '2025-09-03', NULL, 3, 1),
(4, '2025-09-02', 'Plot and Cash', 80000.00, 'Paid', '2025-09-04', 4, 4, 2),
(5, '2025-09-05', 'Cash Only', 50000.00, 'Pending', NULL, NULL, 5, 3),
(6, '2025-09-07', 'Plot and Cash', 70000.00, 'Paid', '2025-09-10', 5, 6, 4),
(7, '2025-09-10', 'Plot and Cash', 60000.00, 'Paid', '2025-09-12', 7, 7, 5),
(8, '2025-09-14', 'Plot and Cash', 75000.00, 'Paid', '2025-09-16', 8, 8, 6),
(9, '2025-09-20', 'Plot and Cash', 90000.00, 'Paid', '2025-09-22', 9, 9, 7),
(10, '2025-09-27', 'Plot and Cash', 65000.00, 'Paid', '2025-09-29', 10, 10, 9);

-- Inserts grievances seed records
INSERT INTO GRIEVANCES (grievance_id, grievance_type, description, submitted_date, resolved_date, status, escalation_level, resolution_notes, household_id, assigned_to) VALUES
(1, 'Compensation Amount', 'Claimed land loss valuation was lower than local market rate.', '2025-08-22', '2025-08-29', 'Resolved', 'Level 1', 'Re-evaluated and adjusted approved amount.', 1, 1),
(2, 'Mutation Delay', 'Land mutation record was pending before claim submission.', '2025-08-15', '2025-08-24', 'Resolved', 'Level 1', 'Mutation verification completed with land office.', 2, 1),
(3, 'Payment Delay', 'Bank transfer delayed beyond standard processing window.', '2025-09-06', NULL, 'In Progress', 'Level 2', 'Forwarded to accounts desk for clearance.', 3, 1),
(4, 'Plot Allocation', 'Requested plot closer to main access road for elderly member.', '2025-09-03', '2025-09-08', 'Resolved', 'Level 1', 'Assigned accessible plot PLT-04.', 4, 2),
(5, 'Verification Pending', 'Field verification visit awaited after erosion report.', '2025-08-21', NULL, 'Open', 'Level 1', 'Scheduled for next field inspection.', 5, 3),
(6, 'Household Data', 'Correction requested in dependent member count.', '2025-08-18', '2025-08-23', 'Resolved', 'Level 1', 'Updated household record after document check.', 6, 4),
(7, 'Payment Mode', 'Requested change from bank transfer to mobile banking.', '2025-09-09', '2025-09-11', 'Resolved', 'Level 1', 'Updated payment preference.', 7, 5),
(8, 'Plot Boundary', 'Clarification requested on plot boundary demarcation.', '2025-09-15', NULL, 'In Progress', 'Level 2', 'Surveyor visit scheduled.', 8, 6),
(9, 'Deed Verification', 'Additional deed copy submitted for share confirmation.', '2025-09-07', '2025-09-14', 'Resolved', 'Level 1', 'Deed verified and accepted.', 9, 7),
(10, 'Utility Access', 'Requested drinking water connection near resettlement site.', '2025-09-28', NULL, 'Open', 'Level 2', 'Coordinating with local engineering unit.', 10, 9);

-- Verifies row counts across all 15 tables
SELECT
    t.name AS TableName,
    SUM(p.rows) AS RowCounts
FROM sys.tables AS t
INNER JOIN sys.partitions AS p
    ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY t.name;
GO

-- ==========================================
-- VIEWS
-- ==========================================

-- Creates the Administrative_Hierarchy view
CREATE OR ALTER VIEW Administrative_Hierarchy AS
SELECT
    dv.division_id,
    dv.division_name,
    dt.district_id,
    dt.district_name,
    m.mouza_id,
    m.upazila_name,
    m.mouza_name,
    m.jl_no
FROM MOUZAS AS m
INNER JOIN DISTRICTS AS dt
    ON m.district_id = dt.district_id
INNER JOIN DIVISIONS AS dv
    ON dt.division_id = dv.division_id;
GO

-- Creates the River_Erosion_Summary view
CREATE OR ALTER VIEW River_Erosion_Summary AS
SELECT
    r.river_id,
    r.river_name,
    r.basin_name,
    r.category,
    COUNT(ee.event_id) AS total_events,
    COALESCE(SUM(ee.area_lost_acres), 0) AS total_area_lost_acres,
    COALESCE(AVG(ee.area_lost_acres), 0) AS avg_area_lost_acres
FROM RIVERS AS r
LEFT JOIN EROSION_EVENTS AS ee
    ON r.river_id = ee.river_id
GROUP BY r.river_id, r.river_name, r.basin_name, r.category;
GO

-- Creates the Household_Relief_Overview view
CREATE OR ALTER VIEW Household_Relief_Overview AS
SELECT
    h.household_id,
    h.household_code,
    h.head_name,
    h.status AS household_status,
    h.vulnerability_score,
    h.poverty_category,
    h.priority_level,
    m.upazila_name,
    m.mouza_name,
    dt.district_name,
    dv.division_name,
    COALESCE(cs.total_claims, 0) AS total_claims,
    COALESCE(cs.total_claimed_bdt, 0) AS total_claimed_bdt,
    COALESCE(cs.total_approved_bdt, 0) AS total_approved_bdt,
    COALESCE(als.total_allocations, 0) AS total_allocations,
    COALESCE(als.total_allocated_bdt, 0) AS total_allocated_bdt,
    COALESCE(als.plot_assigned_flag, 0) AS plot_assigned_flag
FROM HOUSEHOLDS AS h
INNER JOIN MOUZAS AS m
    ON h.mouza_id = m.mouza_id
INNER JOIN DISTRICTS AS dt
    ON m.district_id = dt.district_id
INNER JOIN DIVISIONS AS dv
    ON dt.division_id = dv.division_id
LEFT JOIN (
    SELECT
        household_id,
        COUNT(claim_id) AS total_claims,
        SUM(claimed_amount) AS total_claimed_bdt,
        SUM(approved_amount) AS total_approved_bdt
    FROM CLAIMS
    GROUP BY household_id
) AS cs
    ON h.household_id = cs.household_id
LEFT JOIN (
    SELECT
        household_id,
        COUNT(allocation_id) AS total_allocations,
        SUM(compensation_amount) AS total_allocated_bdt,
        MAX(CASE WHEN plot_id IS NOT NULL THEN 1 ELSE 0 END) AS plot_assigned_flag
    FROM ALLOCATIONS
    GROUP BY household_id
) AS als
    ON h.household_id = als.household_id;
GO

-- Creates the District_Executive_Summary view
CREATE OR ALTER VIEW District_Executive_Summary AS
SELECT
    dt.district_id,
    dt.district_name,
    dv.division_name,
    COALESCE(de.erosion_events_count, 0) AS erosion_events_count,
    COALESCE(de.total_eroded_acres, 0) AS total_eroded_acres,
    COALESCE(dc.affected_households_count, 0) AS affected_households_count,
    COALESCE(dc.total_claimed_bdt, 0) AS total_claimed_bdt,
    COALESCE(dc.total_approved_bdt, 0) AS total_approved_bdt,
    COALESCE(da.total_allocated_bdt, 0) AS total_allocated_bdt,
    COALESCE(da.plots_allocated_count, 0) AS plots_allocated_count
FROM DISTRICTS AS dt
INNER JOIN DIVISIONS AS dv
    ON dt.division_id = dv.division_id
LEFT JOIN (
    SELECT
        m.district_id,
        COUNT(ee.event_id) AS erosion_events_count,
        SUM(ee.area_lost_acres) AS total_eroded_acres
    FROM MOUZAS AS m
    LEFT JOIN LAND_PARCELS AS lp
        ON m.mouza_id = lp.mouza_id
    LEFT JOIN EROSION_EVENTS AS ee
        ON lp.parcel_id = ee.parcel_id
    GROUP BY m.district_id
) AS de
    ON dt.district_id = de.district_id
LEFT JOIN (
    SELECT
        m.district_id,
        COUNT(DISTINCT h.household_id) AS affected_households_count,
        SUM(c.claimed_amount) AS total_claimed_bdt,
        SUM(c.approved_amount) AS total_approved_bdt
    FROM MOUZAS AS m
    LEFT JOIN HOUSEHOLDS AS h
        ON m.mouza_id = h.mouza_id
    LEFT JOIN CLAIMS AS c
        ON h.household_id = c.household_id
    GROUP BY m.district_id
) AS dc
    ON dt.district_id = dc.district_id
LEFT JOIN (
    SELECT
        m.district_id,
        SUM(a.compensation_amount) AS total_allocated_bdt,
        COUNT(a.plot_id) AS plots_allocated_count
    FROM MOUZAS AS m
    LEFT JOIN HOUSEHOLDS AS h
        ON m.mouza_id = h.mouza_id
    LEFT JOIN ALLOCATIONS AS a
        ON h.household_id = a.household_id
    GROUP BY m.district_id
) AS da
    ON dt.district_id = da.district_id;
GO

-- Creates the Resettlement_Plot_Allocation view
CREATE OR ALTER VIEW Resettlement_Plot_Allocation AS
SELECT
    rp.plot_id,
    rp.plot_number,
    rp.area_acres,
    rp.plot_type,
    rp.status AS plot_status,
    rs.site_id,
    rs.site_name,
    m.upazila_name,
    m.mouza_name,
    dt.district_name,
    a.allocation_id,
    a.allocation_type,
    a.payment_status,
    h.household_code,
    h.head_name AS beneficiary_head
FROM RESETTLEMENT_PLOTS AS rp
INNER JOIN RESETTLEMENT_SITES AS rs
    ON rp.site_id = rs.site_id
INNER JOIN MOUZAS AS m
    ON rs.mouza_id = m.mouza_id
INNER JOIN DISTRICTS AS dt
    ON m.district_id = dt.district_id
LEFT JOIN ALLOCATIONS AS a
    ON rp.plot_id = a.plot_id
LEFT JOIN HOUSEHOLDS AS h
    ON a.household_id = h.household_id;
GO

-- Creates the Pending_Grievances_Monitor view
CREATE OR ALTER VIEW Pending_Grievances_Monitor AS
SELECT
    g.grievance_id,
    g.submitted_date,
    DATEDIFF(DAY, g.submitted_date, CAST(GETDATE() AS DATE)) AS open_days,
    g.grievance_type,
    g.status,
    g.escalation_level,
    g.description,
    h.household_code,
    h.head_name,
    h.contact_phone AS household_phone,
    dt.district_name,
    fo.officer_id,
    fo.full_name AS assigned_officer,
    fo.designation AS officer_designation,
    fo.contact_phone AS officer_phone
FROM GRIEVANCES AS g
INNER JOIN HOUSEHOLDS AS h
    ON g.household_id = h.household_id
INNER JOIN MOUZAS AS m
    ON h.mouza_id = m.mouza_id
INNER JOIN DISTRICTS AS dt
    ON m.district_id = dt.district_id
LEFT JOIN FIELD_OFFICERS AS fo
    ON g.assigned_to = fo.officer_id
WHERE g.status <> 'Resolved';
GO

-- ==========================================
-- STORED PROCEDURE & TRIGGER
-- ==========================================

-- Creates the ApproveClaimAndAllocate stored procedure
CREATE OR ALTER PROCEDURE ApproveClaimAndAllocate
    @claim_id INT,
    @approved_amount DECIMAL(14, 2),
    @reviewed_by INT,
    @allocation_type VARCHAR(60) = 'Cash Only',
    @plot_id INT = NULL,
    @payment_status VARCHAR(40) = 'Pending',
    @new_allocation_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @household_id INT;
    DECLARE @claim_status VARCHAR(40);
    DECLARE @next_alloc_id INT;

    SELECT
        @household_id = household_id,
        @claim_status = status
    FROM CLAIMS
    WHERE claim_id = @claim_id;

    IF @household_id IS NULL
    BEGIN
        RAISERROR('Invalid claim_id: Claim does not exist.', 16, 1);
        RETURN;
    END;

    IF @claim_status <> 'Pending'
    BEGIN
        RAISERROR('Only Pending claims can be approved.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (SELECT 1 FROM FIELD_OFFICERS WHERE officer_id = @reviewed_by)
    BEGIN
        RAISERROR('Invalid reviewed_by: Officer does not exist.', 16, 1);
        RETURN;
    END;

    IF @plot_id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM RESETTLEMENT_PLOTS WHERE plot_id = @plot_id)
        BEGIN
            RAISERROR('Invalid plot_id: Resettlement plot does not exist.', 16, 1);
            RETURN;
        END;

        IF EXISTS (SELECT 1 FROM ALLOCATIONS WHERE plot_id = @plot_id)
        BEGIN
            RAISERROR('Plot is already assigned in ALLOCATIONS.', 16, 1);
            RETURN;
        END;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE CLAIMS
        SET status = 'Approved',
            approved_amount = @approved_amount,
            approved_date = CAST(GETDATE() AS DATE),
            reviewed_by = @reviewed_by
        WHERE claim_id = @claim_id;

        IF @new_allocation_id IS NULL
        BEGIN
            SELECT @next_alloc_id = COALESCE(MAX(allocation_id), 0) + 1
            FROM ALLOCATIONS;
        END
        ELSE
        BEGIN
            SET @next_alloc_id = @new_allocation_id;
        END;

        INSERT INTO ALLOCATIONS (
            allocation_id,
            allocation_date,
            allocation_type,
            compensation_amount,
            payment_status,
            payment_date,
            plot_id,
            household_id,
            approved_by
        )
        VALUES (
            @next_alloc_id,
            CAST(GETDATE() AS DATE),
            @allocation_type,
            @approved_amount,
            @payment_status,
            CASE WHEN @payment_status = 'Paid' THEN CAST(GETDATE() AS DATE) ELSE NULL END,
            @plot_id,
            @household_id,
            @reviewed_by
        );

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- Creates the UpdatePlotStatusOnAllocation trigger
CREATE OR ALTER TRIGGER UpdatePlotStatusOnAllocation
ON ALLOCATIONS
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(plot_id)
        RETURN;

    UPDATE rp
    SET rp.status = 'Allocated'
    FROM RESETTLEMENT_PLOTS AS rp
    INNER JOIN inserted AS i
        ON rp.plot_id = i.plot_id
    WHERE i.plot_id IS NOT NULL
      AND rp.status <> 'Allocated';
END;
GO

-- ==========================================
-- Query Part 01: ADMINISTRATIVE & FIELD OFFICERS QUERIES
-- ==========================================

-- Lists districts with their parent division name
SELECT
    dt.district_id,
    dt.district_name,
    dv.division_name
FROM DISTRICTS AS dt
INNER JOIN DIVISIONS AS dv
    ON dt.division_id = dv.division_id
ORDER BY dv.division_name, dt.district_name;

-- Searches mouzas whose name starts with K or contains pur
SELECT mouza_id, upazila_name, mouza_name, jl_no, district_id
FROM MOUZAS
WHERE mouza_name LIKE 'K%' OR mouza_name LIKE '%pur%'
ORDER BY upazila_name, mouza_name;

-- Shows districts that have at least 2 erosion-prone mouzas
SELECT
    district_id,
    COUNT(mouza_id) AS mouza_count
FROM MOUZAS
GROUP BY district_id
HAVING COUNT(mouza_id) >= 2
ORDER BY mouza_count DESC;

-- Queries administrative hierarchy for Rajshahi and Rangpur divisions
SELECT division_name, district_name, upazila_name, mouza_name, jl_no
FROM Administrative_Hierarchy
WHERE division_name IN ('Rajshahi', 'Rangpur')
ORDER BY division_name, district_name, mouza_name;

-- Lists all active field officers ordered alphabetically by full name
SELECT officer_id, full_name, designation, department, contact_phone, district_id
FROM FIELD_OFFICERS
WHERE is_active = 1
ORDER BY full_name ASC;

-- ==========================================
-- Query Part 02: RIVER EROSION & LAND PARCEL QUERIES
-- ==========================================

-- Ranks rivers by total eroded land area using the river erosion summary view
SELECT river_name, basin_name, category, total_events, total_area_lost_acres, avg_area_lost_acres
FROM River_Erosion_Summary
ORDER BY total_area_lost_acres DESC;

-- Shows all rivers and any erosion events linked to them
SELECT
    r.river_id,
    r.river_name,
    r.category,
    ee.event_id,
    ee.event_date,
    ee.area_lost_acres
FROM RIVERS AS r
LEFT JOIN EROSION_EVENTS AS ee
    ON r.river_id = ee.river_id
ORDER BY r.river_name, ee.event_date;

-- Finds erosion events with Severe or High severity ordered by most recent date
SELECT event_id, event_date, area_lost_acres, severity, parcel_id, river_id
FROM EROSION_EVENTS
WHERE severity IN ('Severe', 'High')
ORDER BY event_date DESC;

-- Summarizes total and average eroded area by severity level
SELECT
    severity,
    COUNT(event_id) AS event_count,
    SUM(area_lost_acres) AS total_area_lost,
    AVG(area_lost_acres) AS avg_area_lost
FROM EROSION_EVENTS
GROUP BY severity
ORDER BY total_area_lost DESC;

-- Displays detailed erosion events with parcel dag, river name, and verifying officer
SELECT
    ee.event_id,
    ee.event_date,
    ee.area_lost_acres,
    ee.severity,
    lp.dag_no,
    lp.khatian_no,
    r.river_name,
    fo.full_name AS verified_by_officer
FROM EROSION_EVENTS AS ee
INNER JOIN LAND_PARCELS AS lp
    ON ee.parcel_id = lp.parcel_id
INNER JOIN RIVERS AS r
    ON ee.river_id = r.river_id
LEFT JOIN FIELD_OFFICERS AS fo
    ON ee.verified_by = fo.officer_id
ORDER BY ee.event_date;

-- Orders erosion events per river chronologically and shows previous event date
SELECT
    river_id,
    event_id,
    event_date,
    LAG(event_date) OVER (PARTITION BY river_id ORDER BY event_date, event_id) AS prev_event_date,
    area_lost_acres
FROM EROSION_EVENTS
ORDER BY river_id, event_date;

-- Identifies the top 3 largest eroded land parcels by lost area
WITH RankedLosses AS (
    SELECT
        ee.event_id,
        lp.parcel_id,
        lp.dag_no,
        lp.land_type,
        ee.area_lost_acres,
        ROW_NUMBER() OVER (ORDER BY ee.area_lost_acres DESC, ee.event_id ASC) AS rn
    FROM EROSION_EVENTS AS ee
    INNER JOIN LAND_PARCELS AS lp
        ON ee.parcel_id = lp.parcel_id
)
SELECT event_id, parcel_id, dag_no, land_type, area_lost_acres
FROM RankedLosses
WHERE rn <= 3;

-- Shows household land ownership details including parcel erosion status and mouza location
SELECT
    lo.ownership_id,
    h.household_code,
    h.head_name,
    lo.owned_share,
    lo.mutation_status,
    lp.dag_no,
    lp.erosion_status,
    m.upazila_name,
    m.mouza_name
FROM LAND_OWNERSHIPS AS lo
INNER JOIN HOUSEHOLDS AS h
    ON lo.household_id = h.household_id
INNER JOIN LAND_PARCELS AS lp
    ON lo.parcel_id = lp.parcel_id
INNER JOIN MOUZAS AS m
    ON lp.mouza_id = m.mouza_id
ORDER BY lo.ownership_id;

-- Finds households with more than one land ownership record
SELECT
    household_id,
    COUNT(ownership_id) AS ownership_entries,
    SUM(owned_share) AS combined_share_sum
FROM LAND_OWNERSHIPS
GROUP BY household_id
HAVING COUNT(ownership_id) > 1;

-- ==========================================
-- Query Part 03: HOUSEHOLDS, PERSONS & VULNERABILITY QUERIES
-- ==========================================

-- Retrieves high-vulnerability households with score 80 or above
SELECT household_id, household_code, head_name, vulnerability_score, poverty_category, priority_level
FROM HOUSEHOLDS
WHERE vulnerability_score >= 80
ORDER BY vulnerability_score DESC, household_id ASC;

-- Finds households with vulnerability score above the overall average
SELECT household_id, household_code, head_name, vulnerability_score
FROM HOUSEHOLDS
WHERE vulnerability_score > (
    SELECT AVG(CAST(vulnerability_score AS FLOAT))
    FROM HOUSEHOLDS
    WHERE vulnerability_score IS NOT NULL
)
ORDER BY vulnerability_score DESC;

-- Ranks households within each poverty category by vulnerability score
SELECT
    household_code,
    head_name,
    poverty_category,
    vulnerability_score,
    DENSE_RANK() OVER (
        PARTITION BY poverty_category
        ORDER BY vulnerability_score DESC
    ) AS rank_in_category
FROM HOUSEHOLDS
WHERE vulnerability_score IS NOT NULL;

-- Classifies households into vulnerability tiers and counts special-need indicators
SELECT
    CASE
        WHEN vulnerability_score >= 85 THEN 'Critical'
        WHEN vulnerability_score >= 75 THEN 'High'
        ELSE 'Moderate'
    END AS vulnerability_tier,
    COUNT(*) AS household_count,
    SUM(CAST(female_headed AS INT)) AS female_headed_count,
    SUM(CAST(has_disabled_member AS INT)) AS disabled_member_hh_count,
    SUM(CAST(elderly_headed AS INT)) AS elderly_headed_count
FROM HOUSEHOLDS
GROUP BY
    CASE
        WHEN vulnerability_score >= 85 THEN 'Critical'
        WHEN vulnerability_score >= 75 THEN 'High'
        ELSE 'Moderate'
    END
ORDER BY household_count DESC;

-- Shows household members alongside household vulnerability score and district
SELECT
    p.person_id,
    p.full_name AS member_name,
    p.relation_to_head,
    p.occupation,
    p.is_disabled,
    h.household_code,
    h.vulnerability_score,
    dt.district_name
FROM PERSONS AS p
INNER JOIN HOUSEHOLDS AS h
    ON p.household_id = h.household_id
INNER JOIN MOUZAS AS m
    ON h.mouza_id = m.mouza_id
INNER JOIN DISTRICTS AS dt
    ON m.district_id = dt.district_id
ORDER BY h.household_id, p.person_id;

-- ==========================================
-- Query Part 04: COMPENSATION CLAIMS QUERIES
-- ==========================================

-- Lists claims submitted in August 2025 above 150,000 BDT
SELECT claim_id, household_id, event_id, claimed_amount, approved_amount, status, submitted_date
FROM CLAIMS
WHERE submitted_date BETWEEN '2025-08-01' AND '2025-08-31'
  AND claimed_amount > 150000.00
ORDER BY claimed_amount DESC;

-- Shows distinct payment modes used across claims
SELECT DISTINCT payment_mode
FROM CLAIMS
WHERE payment_mode IS NOT NULL
ORDER BY payment_mode;

-- Aggregates claimed and approved amounts by claim status
SELECT
    status,
    COUNT(claim_id) AS total_claims,
    COALESCE(SUM(claimed_amount), 0) AS total_claimed,
    COALESCE(SUM(approved_amount), 0) AS total_approved
FROM CLAIMS
GROUP BY status;

-- Joins claims with household details and erosion event dates
SELECT
    c.claim_id,
    h.household_code,
    h.head_name,
    ee.event_date AS erosion_date,
    c.submitted_date,
    c.claimed_amount,
    c.approved_amount,
    c.status
FROM CLAIMS AS c
INNER JOIN HOUSEHOLDS AS h
    ON c.household_id = h.household_id
INNER JOIN EROSION_EVENTS AS ee
    ON c.event_id = ee.event_id
ORDER BY c.claim_id;

-- Lists households that have at least one submitted claim
SELECT h.household_id, h.household_code, h.head_name, h.priority_level
FROM HOUSEHOLDS AS h
WHERE EXISTS (
    SELECT 1
    FROM CLAIMS AS c
    WHERE c.household_id = h.household_id
)
ORDER BY h.household_id;

-- Retrieves claims with claimed amount at or above the highest approved amount
SELECT claim_id, household_id, claimed_amount, approved_amount, status
FROM CLAIMS
WHERE claimed_amount >= (
    SELECT MAX(approved_amount)
    FROM CLAIMS
    WHERE approved_amount IS NOT NULL
);

-- Calculates running total of approved compensation over approval dates
SELECT
    claim_id,
    approved_date,
    approved_amount,
    SUM(approved_amount) OVER (
        ORDER BY approved_date, claim_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_approved_bdt
FROM CLAIMS
WHERE status = 'Approved' AND approved_amount IS NOT NULL
ORDER BY approved_date, claim_id;

-- Compares each claim amount against the household average claim amount
SELECT
    claim_id,
    household_id,
    claimed_amount,
    CAST(AVG(claimed_amount) OVER (PARTITION BY household_id) AS DECIMAL(14, 2)) AS avg_household_claim,
    claimed_amount - AVG(claimed_amount) OVER (PARTITION BY household_id) AS diff_from_avg
FROM CLAIMS
ORDER BY household_id, claim_id;

-- Summarizes claim counts and approved totals by payment mode
SELECT
    COUNT(*) AS total_claims,
    SUM(CASE WHEN payment_mode = 'Bank Transfer' THEN 1 ELSE 0 END) AS bank_transfer_claims,
    SUM(CASE WHEN payment_mode = 'Mobile Banking' THEN 1 ELSE 0 END) AS mobile_banking_claims,
    COALESCE(SUM(CASE WHEN payment_mode = 'Bank Transfer' THEN approved_amount ELSE 0 END), 0) AS bank_approved_bdt,
    COALESCE(SUM(CASE WHEN payment_mode = 'Mobile Banking' THEN approved_amount ELSE 0 END), 0) AS mobile_approved_bdt
FROM CLAIMS;

-- Shows claim deduction amount and approval percentage per claim
SELECT
    claim_id,
    household_id,
    claimed_amount,
    approved_amount,
    CASE
        WHEN approved_amount IS NOT NULL THEN claimed_amount - approved_amount
        ELSE NULL
    END AS deduction_bdt,
    CASE
        WHEN approved_amount IS NOT NULL AND claimed_amount > 0
            THEN CAST((approved_amount * 100.0) / claimed_amount AS DECIMAL(5, 2))
        ELSE NULL
    END AS approval_pct
FROM CLAIMS
ORDER BY claim_id;

-- ==========================================
-- Query Part 05: RESETTLEMENT SITES, PLOTS & ALLOCATIONS QUERIES
-- ==========================================

-- Finds resettlement sites that have no plots listed in RESETTLEMENT_PLOTS
SELECT
    rs.site_id,
    rs.site_name,
    rs.total_plots,
    rs.available_plots,
    m.mouza_name
FROM RESETTLEMENT_SITES AS rs
INNER JOIN MOUZAS AS m
    ON rs.mouza_id = m.mouza_id
LEFT JOIN RESETTLEMENT_PLOTS AS rp
    ON rs.site_id = rp.site_id
WHERE rp.plot_id IS NULL
ORDER BY rs.site_id;

-- Finds resettlement plots not yet assigned in ALLOCATIONS
SELECT rp.plot_id, rp.plot_number, rp.area_acres, rp.status, rp.site_id
FROM RESETTLEMENT_PLOTS AS rp
WHERE NOT EXISTS (
    SELECT 1
    FROM ALLOCATIONS AS a
    WHERE a.plot_id = rp.plot_id
)
ORDER BY rp.plot_id;

-- Lists allocations with household head, plot number, and resettlement site
SELECT
    a.allocation_id,
    a.allocation_date,
    a.allocation_type,
    a.compensation_amount,
    a.payment_status,
    h.household_code,
    h.head_name,
    rp.plot_number,
    rs.site_name
FROM ALLOCATIONS AS a
INNER JOIN HOUSEHOLDS AS h
    ON a.household_id = h.household_id
LEFT JOIN RESETTLEMENT_PLOTS AS rp
    ON a.plot_id = rp.plot_id
LEFT JOIN RESETTLEMENT_SITES AS rs
    ON rp.site_id = rs.site_id
ORDER BY a.allocation_id;

-- Summarizes total compensation by allocation type and payment status
SELECT
    allocation_type,
    payment_status,
    COUNT(allocation_id) AS allocation_count,
    SUM(compensation_amount) AS total_compensation
FROM ALLOCATIONS
GROUP BY allocation_type, payment_status
ORDER BY allocation_type, payment_status;

-- Finds households that submitted a claim but have no allocation yet
SELECT household_id
FROM CLAIMS
EXCEPT
SELECT household_id
FROM ALLOCATIONS;

-- Compares approved claims against allocated cash per household
WITH ClaimTotals AS (
    SELECT household_id, COALESCE(SUM(approved_amount), 0) AS approved_sum
    FROM CLAIMS
    GROUP BY household_id
),
AllocationTotals AS (
    SELECT household_id, COALESCE(SUM(compensation_amount), 0) AS allocated_sum
    FROM ALLOCATIONS
    GROUP BY household_id
)
SELECT
    h.household_code,
    h.head_name,
    COALESCE(ct.approved_sum, 0) AS approved_sum,
    COALESCE(at.allocated_sum, 0) AS allocated_sum,
    COALESCE(ct.approved_sum, 0) - COALESCE(at.allocated_sum, 0) AS unallocated_balance
FROM HOUSEHOLDS AS h
LEFT JOIN ClaimTotals AS ct
    ON h.household_id = ct.household_id
LEFT JOIN AllocationTotals AS at
    ON h.household_id = at.household_id
ORDER BY h.household_id;

-- Shows household relief overview ordered by total allocated amount
SELECT
    household_code,
    head_name,
    district_name,
    vulnerability_score,
    total_claimed_bdt,
    total_approved_bdt,
    total_allocated_bdt,
    plot_assigned_flag
FROM Household_Relief_Overview
ORDER BY total_allocated_bdt DESC, household_id;

-- Shows district-level executive summary ordered by eroded land area
SELECT
    district_name,
    division_name,
    erosion_events_count,
    total_eroded_acres,
    affected_households_count,
    total_claimed_bdt,
    total_approved_bdt,
    total_allocated_bdt,
    plots_allocated_count
FROM District_Executive_Summary
ORDER BY total_eroded_acres DESC;

-- ==========================================
-- Query Part 06: GRIEVANCES, CONTACTS & SAFE DML OPERATIONS
-- ==========================================

-- Counts grievances per officer for officers handling 2 or more cases
SELECT
    assigned_to AS officer_id,
    COUNT(grievance_id) AS grievance_count
FROM GRIEVANCES
WHERE assigned_to IS NOT NULL
GROUP BY assigned_to
HAVING COUNT(grievance_id) >= 2
ORDER BY grievance_count DESC;

-- Categorizes grievances by resolution status and escalation level
SELECT
    grievance_id,
    household_id,
    grievance_type,
    status,
    escalation_level,
    CASE
        WHEN status = 'Resolved' THEN 'Closed'
        WHEN escalation_level = 'Level 2' THEN 'Escalated Action Needed'
        ELSE 'Standard Follow-up'
    END AS action_bucket
FROM GRIEVANCES
ORDER BY grievance_id;

-- Combines household heads and field officers into a contact directory
SELECT
    'Household Head' AS role_type,
    head_name AS full_name,
    contact_phone
FROM HOUSEHOLDS
WHERE contact_phone IS NOT NULL
UNION
SELECT
    'Field Officer' AS role_type,
    full_name,
    contact_phone
FROM FIELD_OFFICERS
WHERE contact_phone IS NOT NULL
ORDER BY role_type, full_name;

-- Approves pending claim 5 and creates allocation 11 with plot 6
EXEC ApproveClaimAndAllocate
    @claim_id = 5,
    @approved_amount = 85000.00,
    @reviewed_by = 3,
    @allocation_type = 'Plot and Cash',
    @plot_id = 6,
    @payment_status = 'Pending',
    @new_allocation_id = 11;

-- Verifies that plot 6 status became Allocated after claim 5 approval
SELECT plot_id, plot_number, area_acres, plot_type, status, site_id
FROM RESETTLEMENT_PLOTS
WHERE plot_id = 6;

-- Safely marks pending cash-only allocation 5 as Paid
BEGIN TRANSACTION;
UPDATE ALLOCATIONS
SET payment_status = 'Paid',
    payment_date = CAST(GETDATE() AS DATE)
WHERE allocation_id = 5
  AND payment_status = 'Pending';
COMMIT TRANSACTION;

-- Safely escalates open grievance 5 to In Progress with Level 2 escalation
BEGIN TRANSACTION;
UPDATE GRIEVANCES
SET status = 'In Progress',
    escalation_level = 'Level 2',
    resolution_notes = 'Escalated for joint site inspection.'
WHERE grievance_id = 5
  AND status = 'Open';
COMMIT TRANSACTION;

-- Safely deletes a cancelled grievance record if present
BEGIN TRANSACTION;
DELETE FROM GRIEVANCES
WHERE grievance_id = 999
  AND status = 'Cancelled';
COMMIT TRANSACTION;
