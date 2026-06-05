DROP TABLE IF EXISTS heart_attack_prediction;

CREATE TABLE heart_attack_prediction (
    patient_id VARCHAR(20) PRIMARY KEY,
    age INT,
    sex VARCHAR(10),
    cholesterol INT,
    blood_pressure VARCHAR(15),
    heart_rate INT,
    diabetes INT,
    family_history INT,
    smoking INT,
    obesity INT,
    alcohol_consumption INT,
    exercise_hours_per_week NUMERIC,
    diet VARCHAR(20),
    previous_heart_problems INT,
    medication_use INT,
    stress_level INT,
    sedentary_hours_per_day NUMERIC,
    income INT,
    bmi NUMERIC,
    triglycerides INT,
    physical_activity_days_per_week INT,
    sleep_hours_per_day INT,
    country TEXT,
    continent TEXT,
    hemisphere TEXT,
    heart_attack_risk INT
);

SELECT COUNT (*) FROM heart_attack_prediction

-- Create staging table
CREATE TABLE raw_heart_data (
    patient_id TEXT,
    age INT,
    sex TEXT,
    cholesterol INT,
    blood_pressure TEXT, -- Handled as text to support "158/88" format
    heart_rate INT,
    diabetes INT,
    family_history INT,
    smoking INT,
    obesity INT,
    alcohol_consumption INT,
    exercise_hours NUMERIC,
    diet TEXT,
    prev_heart_problems INT,
    med_use INT,
    stress_level INT,
    sedentary_hours NUMERIC,
    income INT,
    bmi NUMERIC,
    triglycerides INT,
    physical_activity_days INT,
    sleep_hours INT,
    country TEXT,
    continent TEXT,
    hemisphere TEXT,
    heart_attack_risk INT
);

--cleaning original heart attack data
CREATE TABLE heart_attack_clean (
    patient_id VARCHAR(20) PRIMARY KEY,
    age INT,
    sex VARCHAR(10),
    cholesterol INT,
    bp_systolic INT,       -- Split from original
    bp_diastolic INT,      -- Split from original
    heart_rate INT,
    is_diabetic BOOLEAN,   -- Converted to Boolean for better SQL logic
    has_family_history BOOLEAN,
    is_smoker BOOLEAN,
    is_obese BOOLEAN,
    exercise_hours_weekly NUMERIC(5,2), -- Rounded precision
    diet_type VARCHAR(20),
    stress_level INT,
    sedentary_hours_daily NUMERIC(5,2),
    annual_income INT,
    bmi NUMERIC(4,1),
    triglycerides INT,
    country VARCHAR(100),
    continent VARCHAR(100),
    heart_attack_risk INT
);

--continue cleaning
INSERT INTO heart_attack_clean
SELECT 
    patient_id,
    age,
    TRIM(sex),
    cholesterol,
    -- SPLIT Blood Pressure into Systolic and Diastolic
    CAST(SPLIT_PART(blood_pressure, '/', 1) AS INT),
    CAST(SPLIT_PART(blood_pressure, '/', 2) AS INT),
    heart_rate,
    -- Convert 0/1 to Boolean
    CASE WHEN diabetes = 1 THEN TRUE ELSE FALSE END,
    CASE WHEN family_history = 1 THEN TRUE ELSE FALSE END,
    CASE WHEN smoking = 1 THEN TRUE ELSE FALSE END,
    CASE WHEN obesity = 1 THEN TRUE ELSE FALSE END,
    -- Round long decimals to 2 places
    ROUND (exercise_hours_per_week, 2), 
    TRIM(diet),
    stress_level,
    ROUND(sedentary_hours_per_day, 2),
    income,
    ROUND(bmi, 1),
    triglycerides,
    TRIM(country),
    TRIM(continent),
    heart_attack_risk
FROM heart_attack_prediction;

--run to ensure clenaing was succesful
SELECT bp_systolic, bp_diastolic FROM heart_attack_clean LIMIT 5;

--check for nulls
SELECT count(*) FROM heart_attack_clean WHERE bp_systolic IS NULL;

--check value ranges
SELECT MIN(bmi), MAX(bmi), AVG(bmi) FROM heart_attack_clean;

--determine gender most at risk 
SELECT 
    sex, 
    COUNT(*) AS total_patients, 
    SUM(heart_attack_risk) AS heart_attack_cases,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage
FROM heart_attack_prediction
GROUP BY sex
ORDER BY risk_percentage DESC;

--determine age-based risk 
SELECT 
    CASE 
        WHEN age < 30 THEN '20-29'
        WHEN age BETWEEN 30 AND 39 THEN '30-39'
        WHEN age BETWEEN 40 AND 49 THEN '40-49'
        WHEN age BETWEEN 50 AND 59 THEN '50-59'
        WHEN age BETWEEN 60 AND 69 THEN '60-69'
        WHEN age BETWEEN 70 AND 79 THEN '70-79'
        ELSE '80+' 
    END AS age_range,
    COUNT(*) AS total_patients,
    SUM(heart_attack_risk) AS heart_attack_cases,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage
FROM heart_attack_prediction
GROUP BY age_range
ORDER BY risk_percentage DESC;

--how does lifestyle choices affect heart attack risk
WITH lifestyle_profiles AS (
    SELECT 
        CASE 
            WHEN smoking = 1 AND alcohol_consumption = 1 AND obesity = 1 THEN 'High Risk (Smoker, Drinker, Obese)'
            WHEN smoking = 1 AND obesity = 1 AND alcohol_consumption = 0 THEN 'Smoker & Obese (Non-Drinker)'
            WHEN smoking = 1 AND alcohol_consumption = 1 AND obesity = 0 THEN 'Smoker & Drinker (Non-Obese)'
            WHEN alcohol_consumption = 1 AND obesity = 1 AND smoking = 0 THEN 'Drinker & Obese (Non-Smoker)'
            WHEN smoking = 1 AND alcohol_consumption = 0 AND obesity = 0 THEN 'Smoker Only'
            WHEN obesity = 1 AND smoking = 0 AND alcohol_consumption = 0 THEN 'Obese Only'
            WHEN alcohol_consumption = 1 AND smoking = 0 AND obesity = 0 THEN 'Drinker Only'
            ELSE 'Low Risk Baseline (No Smoking, No Alcohol, Not Obese)'
        END AS lifestyle_profile,
        heart_attack_risk
    FROM heart_attack_prediction
)
SELECT 
    lifestyle_profile,
    COUNT(*) AS total_patients,
    SUM(heart_attack_risk) AS heart_attack_cases,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage
FROM lifestyle_profiles
GROUP BY lifestyle_profile
ORDER BY risk_percentage DESC;

--impact of continent on heart atatck risk
SELECT 
    continent,
    COUNT(*) AS total_patients,
    SUM(heart_attack_risk) AS heart_attack_cases,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage
FROM heart_attack_prediction
GROUP BY continent
ORDER BY risk_percentage DESC;

--impact of country on heart attack risk
SELECT 
    country,
    COUNT(*) AS total_patients,
    SUM(heart_attack_risk) AS heart_attack_cases,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage
FROM heart_attack_prediction
GROUP BY country
ORDER BY risk_percentage DESC
LIMIT 10;

--evaluatingimpact of income disparity on risk
WITH income_groups AS (
    SELECT
        patient_id,
        Income,
        heart_attack_risk,
        BMI,
        Cholesterol,
        
        CASE
            WHEN Income < 75000 THEN 'Low Income'
            WHEN Income BETWEEN 75000 AND 149999 THEN 'Lower-Middle Income'
            WHEN Income BETWEEN 150000 AND 249999 THEN 'Upper-Middle Income'
            ELSE 'High Income'
        END AS income_category

    FROM heart_attack_prediction
)

SELECT
    income_category,
    COUNT(*) AS total_patients,
    
    SUM(heart_attack_risk) AS heart_attack_cases,
    
    ROUND(
        100.0 * SUM(heart_attack_risk) / COUNT(*),
        2
    ) AS heart_attack_risk_percent,
    
    ROUND(AVG(BMI), 2) AS avg_bmi,
    ROUND(AVG(Cholesterol), 2) AS avg_cholesterol

FROM income_groups

GROUP BY income_category

ORDER BY
    CASE income_category
        WHEN 'Low Income' THEN 1
        WHEN 'Lower-Middle Income' THEN 2
        WHEN 'Upper-Middle Income' THEN 3
        WHEN 'High Income' THEN 4
    END;

---running income disparity as quartile
WITH income AS (
    SELECT
        heart_attack_risk,
        income,
        NTILE(4) OVER (ORDER BY income) AS income_quartile
    FROM heart_attack_prediction
)
SELECT
    income_quartile,
    MIN(income) AS min_income,
    MAX(income) AS max_income,
    ROUND(AVG(heart_attack_risk) * 100, 2) AS risk_percentage,
    COUNT(*) AS patient_count
FROM income
GROUP BY income_quartile
ORDER BY income_quartile;