-- ============================================================
-- VUA-SEN307 Lab 7: Views, Stored Procedures and Triggers
-- Name: Israel Funom Auta
-- Matric: VUG/SEN/24/12712
-- ============================================================

USE sen307_12712;

-- ============================================================
-- PART 1: A View (student_course_summary)
-- ============================================================
CREATE OR REPLACE VIEW student_course_summary AS
SELECT s.student_id, s.matric_no, s.full_name,
       COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e ON s.student_id = e.student_id
GROUP BY s.student_id, s.matric_no, s.full_name;

-- Query all students from the view
SELECT * FROM student_course_summary ORDER BY total_courses DESC;

-- Your turn: List only students with 3 or more courses
SELECT * FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC, full_name ASC;

-- Explanation: A view is better than copying the same JOIN into every query because it centralizes the join and grouping logic in one place, reduces query length and syntax mistakes, hides table complexity, and ensures any future schema or logic update only needs to be changed once in the view definition.

-- ============================================================
-- PART 2: A Stored Procedure (enroll_student)
-- ============================================================
DROP PROCEDURE IF EXISTS enroll_student;
DELIMITER //
CREATE PROCEDURE enroll_student (IN p_student_id INT, IN p_course_id INT)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM Enrolment
        WHERE student_id = p_student_id AND course_id = p_course_id
    ) THEN
        INSERT INTO Enrolment (student_id, course_id) VALUES (p_student_id, p_course_id);
        SELECT 'Enrolment successful' AS message;
    ELSE
        SELECT 'Student is already registered for this course' AS message;
    END IF;
END //
DELIMITER ;

-- Test 1 (Valid call - Student 19 is not yet enrolled in Course 2):
CALL enroll_student(19, 2);

-- Test 2 (Invalid/Duplicate call - Student 19 is now already registered for Course 2):
CALL enroll_student(19, 2);

-- ============================================================
-- PART 3: A Trigger (Maximum Capacity of 40 Students)
-- ============================================================
DROP TRIGGER IF EXISTS trg_enrolment_capacity;
DELIMITER //
CREATE TRIGGER trg_enrolment_capacity
BEFORE INSERT ON Enrolment
FOR EACH ROW
BEGIN
    DECLARE current_count INT;
    SELECT COUNT(*) INTO current_count
    FROM Enrolment
    WHERE course_id = NEW.course_id
      AND academic_session = NEW.academic_session;

    IF current_count >= 40 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Enrolment rejected: course has reached its maximum capacity of 40 students';
    END IF;
END //
DELIMITER ;

-- ============================================================
-- PART 4: Testing the Trigger & Cleanup
-- ============================================================
-- 1. Create 40 temporary test students
SET SESSION cte_max_recursion_depth = 1000;
INSERT INTO Student (matric_no, full_name)
WITH RECURSIVE seq (n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 40
)
SELECT CONCAT('CAP', LPAD(n, 4, '0')), CONCAT('Capacity Test ', n) FROM seq;

-- 2. Fill course 3 up to exactly 40 students
SET @needed = 40 - (SELECT COUNT(*) FROM Enrolment WHERE course_id = 3);
PREPARE fill FROM
'INSERT INTO Enrolment (student_id, course_id)
 SELECT student_id, 3 FROM Student
 WHERE matric_no LIKE ''CAP%'' ORDER BY student_id LIMIT ?';
EXECUTE fill USING @needed;
DEALLOCATE PREPARE fill;

SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;

-- 3. Attempt to add a 41st student (Must fail with Error 1644)
CALL enroll_student((SELECT student_id FROM Student WHERE matric_no = 'CAP0040'), 3);

-- 4. Remove temporary test data (Cleanup)
SET SQL_SAFE_UPDATES = 0;
DELETE FROM Enrolment
WHERE student_id IN (SELECT student_id FROM Student WHERE matric_no LIKE 'CAP%');
DELETE FROM Student WHERE matric_no LIKE 'CAP%';
SET SQL_SAFE_UPDATES = 1;