from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db

# Create advisor blueprint (NOT login_bp)
advisor_bp = Blueprint('advisor', __name__)

@advisor_bp.route('/advisor/students/<int:advisor_id>', methods=['GET'])
def get_advisor_students(advisor_id):
    """Get all students assigned to an advisor"""
    try:
        # Get students with their latest diagnosis
        result = db.session.execute(
            text("""
                SELECT 
                    s.Student_Arid_No,
                    s.First_Name,
                    s.Last_Name,
                    s.Email,
                    s.Department,
                    s.Current_Semester,
                    s.CGPA,
                    s.Gender,
                    -- Latest diagnosis info (FIXED: Use actual column names)
                    dr.Session_Number,
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent,
                    dr.Date_Taken,
                    dr.Is_Combined,
                    -- Check if high risk (for alerting advisor)
                    CASE 
                        WHEN dr.Severity_Label = 'High' THEN 1 
                        ELSE 0 
                    END as Is_High_Risk
                FROM Students s
                LEFT JOIN (
                    SELECT Student_Arid_No, Session_Number, Severity_Label,
                           Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent,
                           Date_Taken, Is_Combined,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON s.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE s.Advisor_ID = :advisor_id
                ORDER BY 
                    CASE WHEN dr.Severity_Label = 'High' THEN 0 ELSE 1 END,
                    dr.Date_Taken DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        students = []
        for row in result.fetchall():
            students.append({
                'arid_no': row[0],
                'first_name': row[1],
                'last_name': row[2],
                'email': row[3],
                'department': row[4],
                'semester': row[5],
                'cgpa': float(row[6]) if row[6] else None,
                'gender': row[7],
                'latest_session': row[8],
                'overall_level': row[9],                    # Severity_Label
                'stress_percent': float(row[10]) if row[10] else 0,    # Final_Stress_Percent
                'anxiety_percent': float(row[11]) if row[11] else 0,   # Final_Anxiety_Percent
                'depression_percent': float(row[12]) if row[12] else 0, # Final_Depression_Percent
                'last_assessment_date': row[13].isoformat() if row[13] else None,
                'is_full_assessment': row[14] == 1 if row[14] else False,
                'is_high_risk': row[15] == 1,
                'student_name': f"{row[1]} {row[2]}"
            })
        
        # Count high risk students
        high_risk_count = sum(1 for s in students if s['is_high_risk'])
        
        return jsonify({
            'success': True,
            'students': students,
            'total_students': len(students),
            'high_risk_count': high_risk_count
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Advisor Students Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_bp.route('/advisor/student-dashboard/<arid_no>', methods=['GET'])
def get_student_dashboard_for_advisor(arid_no):
    """Get complete student dashboard data for advisor viewing"""
    try:
        # 1. Get student basic info
        student_result = db.session.execute(
            text("""
                SELECT Student_Arid_No, First_Name, Last_Name, Email, 
                       Department, Current_Semester, CGPA, Gender, Advisor_ID
                FROM Students 
                WHERE Student_Arid_No = :arid
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not student_result:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
            
        # 2. Get latest diagnosis (FIXED: Use actual column names)
        diagnosis_result = db.session.execute(
            text("""
                SELECT TOP 1 Session_Number, Severity_Label, Final_Stress_Percent, 
                       Final_Anxiety_Percent, Final_Depression_Percent, Date_Taken, Is_Combined
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Session_Number DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        # 3. Get session history (FIXED: Use actual column names)
        sessions_result = db.session.execute(
            text("""
                SELECT Session_Number, Severity_Label, Final_Stress_Percent,
                       Final_Anxiety_Percent, Final_Depression_Percent, Date_Taken, Is_Combined
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Session_Number DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        sessions = [{
            'session_number': s[0],
            'severity': s[1],
            'stress_percent': float(s[2]) if s[2] else 0,
            'anxiety_percent': float(s[3]) if s[3] else 0,
            'depression_percent': float(s[4]) if s[4] else 0,
            'date': s[5].isoformat() if s[5] else None,
            'is_combined': s[6] == 1 if s[6] else False
        } for s in sessions]
        
        # 4. Get remedies
        remedies_result = db.session.execute(
            text("""
                SELECT r.Title, r.Description, r.Remedy_Type, ra.Status,
                       r.Duration_Minutes, r.Resource_Link
                FROM Remedy_Assignment ra
                JOIN Remedy_Library r ON ra.Remedy_ID = r.Remedy_ID
                WHERE ra.Student_Arid_No = :arid
                ORDER BY ra.Date_Assigned DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        remedies = [{
            'title': r[0],
            'description': r[1],
            'type': r[2],
            'status': r[3],
            'duration': r[4],
            'resource_link': r[5]
        } for r in remedies]
        
        # 5. Get weekly check-ins
        weekly_result = db.session.execute(
            text("""
                SELECT Week_Start_Date, Avg_Mood_Score, Productivity_Score,
                       Social_Connection_Score, Overall_Week_Score
                FROM Weekly_Checkins
                WHERE Student_Arid_No = :arid
                ORDER BY Week_Start_Date DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        weekly = [{
            'week_start': w[0].isoformat() if w[0] else None,
            'mood': float(w[1]) if w[1] else 0,
            'productivity': float(w[2]) if w[2] else 0,
            'social': float(w[3]) if w[3] else 0,
            'overall': float(w[4]) if w[4] else 0
        } for w in weekly]
        
        # 6. Get daily check-ins
        daily_result = db.session.execute(
            text("""
                SELECT Checkin_Date, Mood_Score, Sleep_Hours, Stress_Level,
                       Study_Hours, Day_Status
                FROM Daily_Checkins
                WHERE Student_Arid_No = :arid
                ORDER BY Checkin_Date DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        daily = [{
            'date': d[0].isoformat() if d[0] else None,
            'mood': float(d[1]) if d[1] else 0,
            'sleep': float(d[2]) if d[2] else 0,
            'stress': float(d[3]) if d[3] else 0,
            'study': float(d[4]) if d[4] else 0,
            'status': d[5]
        } for d in daily]
        
        return jsonify({
            'success': True,
            'student': {
                'arid_no': student_result[0],
                'first_name': student_result[1],
                'last_name': student_result[2],
                'email': student_result[3],
                'department': student_result[4],
                'semester': student_result[5],
                'cgpa': float(student_result[6]) if student_result[6] else None,
                'gender': student_result[7],
                'advisor_id': student_result[8]
            },
            'current_health': {
                'session_number': diagnosis_result[0] if diagnosis_result else None,
                'overall_level': diagnosis_result[1] if diagnosis_result else 'Unknown',  # Severity_Label
                'stress_percent': float(diagnosis_result[2]) if diagnosis_result and diagnosis_result[2] else 0,
                'anxiety_percent': float(diagnosis_result[3]) if diagnosis_result and diagnosis_result[3] else 0,
                'depression_percent': float(diagnosis_result[4]) if diagnosis_result and diagnosis_result[4] else 0,
                'date_taken': diagnosis_result[5].isoformat() if diagnosis_result and diagnosis_result[5] else None,
                'is_combined': diagnosis_result[6] == 1 if diagnosis_result and diagnosis_result[6] else False
            },
            'sessions': sessions,
            'remedies': remedies,
            'weekly_checkins': weekly,
            'daily_checkins': daily
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Student Dashboard Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_bp.route('/advisor/alerts/<int:advisor_id>', methods=['GET'])
def get_advisor_alerts(advisor_id):
    """Get high risk alerts for advisor"""
    try:
        result = db.session.execute(
            text("""
                SELECT s.Student_Arid_No, s.First_Name, s.Last_Name,
                       dr.Session_Number, dr.Severity_Label, dr.Date_Taken
                FROM Students s
                JOIN Diagnosis_Results dr ON s.Student_Arid_No = dr.Student_Arid_No
                INNER JOIN (
                    SELECT Student_Arid_No, MAX(Session_Number) as MaxSession
                    FROM Diagnosis_Results
                    GROUP BY Student_Arid_No
                ) latest ON dr.Student_Arid_No = latest.Student_Arid_No 
                         AND dr.Session_Number = latest.MaxSession
                WHERE s.Advisor_ID = :advisor_id
                  AND dr.Severity_Label = 'High'
                  AND dr.Date_Taken >= DATEADD(day, -7, GETDATE())
                ORDER BY dr.Date_Taken DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        alerts = [{
            'arid_no': row[0],
            'student_name': f"{row[1]} {row[2]}",
            'session_number': row[3],
            'risk_level': row[4],           # Severity_Label
            'date': row[5].isoformat() if row[5] else None
        } for row in result.fetchall()]
        
        return jsonify({
            'success': True,
            'alerts': alerts,
            'unread_count': len(alerts)
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


        # ============================================================================
# DAILY / CRITICAL REPORT CONFIG ENDPOINTS (NEW - ADD AT BOTTOM OF FILE)
# ============================================================================

@advisor_bp.route('/config/report-mode', methods=['GET'])
def get_report_mode():
    """Get current advisor report mode (daily or critical)"""
    try:
        result = db.session.execute(
            text("SELECT Config_Value FROM System_Config WHERE Config_Key = 'advisor_report_mode'")
        ).fetchone()
        
        mode = result[0] if result else 'daily'
        
        return jsonify({
            'success': True,
            'report_mode': mode,  # 'daily' or 'critical'
            'message': f'Current mode: {mode}'
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_bp.route('/config/report-mode', methods=['PUT'])
def set_report_mode():
    """Admin sets report mode: 'daily' or 'critical'"""
    try:
        data = request.get_json()
        mode = data.get('mode', 'daily')
        
        if mode not in ['daily', 'critical']:
            return jsonify({'success': False, 'message': 'Mode must be daily or critical'}), 400
        
        # Update or insert
        db.session.execute(
            text("""
                IF EXISTS (SELECT 1 FROM System_Config WHERE Config_Key = 'advisor_report_mode')
                    UPDATE System_Config 
                    SET Config_Value = :mode, Updated_At = GETDATE()
                    WHERE Config_Key = 'advisor_report_mode'
                ELSE
                    INSERT INTO System_Config (Config_Key, Config_Value, Description)
                    VALUES ('advisor_report_mode', :mode, 'Advisor report view mode')
            """),
            {'mode': mode}
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'report_mode': mode,
            'message': f'Report mode updated to: {mode}'
        }), 200
        
    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_bp.route('/advisor/daily-reports/<int:advisor_id>', methods=['GET'])
def get_daily_reports(advisor_id):
    """Get ALL students' daily check-ins for advisor (Daily Report mode)"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    s.Student_Arid_No,
                    s.First_Name,
                    s.Last_Name,
                    s.Department,
                    dc.Checkin_Date,
                    dc.Mood_Score,
                    dc.Sleep_Hours,
                    dc.Stress_Level,
                    dc.Daily_Severity_Score,
                    dc.Day_Status,
                    dc.Calendar_Color,
                    dc.Mood_Severity,
                    dc.Stress_Severity,
                    dc.Sleep_Severity,
                    -- High risk flag based on daily severity or diagnosis
                    CASE 
                        WHEN dc.Daily_Severity_Score >= 30 THEN 1
                        WHEN dc.Day_Status = 'Critical' THEN 1
                        ELSE 0
                    END as Is_Critical_Today
                FROM Students s
                LEFT JOIN Daily_Checkins dc ON s.Student_Arid_No = dc.Student_Arid_No
                LEFT JOIN (
                    SELECT Student_Arid_No, MAX(Checkin_Date) as MaxDate
                    FROM Daily_Checkins
                    GROUP BY Student_Arid_No
                ) latest ON dc.Student_Arid_No = latest.Student_Arid_No 
                         AND dc.Checkin_Date = latest.MaxDate
                WHERE s.Advisor_ID = :advisor_id
                  AND dc.Checkin_Date IS NOT NULL
                ORDER BY 
                                        CASE WHEN dc.Daily_Severity_Score >= 30 THEN 0 ELSE 1 END,
                    dc.Checkin_Date DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        reports = []
        for row in result.fetchall():
            reports.append({
                'arid_no': row[0],
                'student_name': f"{row[1]} {row[2]}",
                'department': row[3],
                'checkin_date': row[4].isoformat() if row[4] else None,
                'mood_score': float(row[5]) if row[5] else 0,
                'sleep_hours': float(row[6]) if row[6] else 0,
                'stress_level': float(row[7]) if row[7] else 0,
                'daily_severity_score': float(row[8]) if row[8] else 0,
                'day_status': row[9],
                'calendar_color': row[10],
                'mood_severity': float(row[11]) if row[11] else 0,
                'stress_severity': float(row[12]) if row[12] else 0,
                'sleep_severity': float(row[13]) if row[13] else 0,
                'is_critical_today': row[14] == 1,
                'is_high_risk': row[14] == 1  # For consistent frontend naming
            })
        
        return jsonify({
            'success': True,
            'reports': reports,
            'total_reports': len(reports),
            'critical_count': sum(1 for r in reports if r['is_critical_today']),
            'mode': 'daily'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Daily Reports Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_bp.route('/advisor/critical-reports/<int:advisor_id>', methods=['GET'])
def get_critical_reports(advisor_id):
    """Get ONLY high-risk students' daily check-ins (Critical Report mode)"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    s.Student_Arid_No,
                    s.First_Name,
                    s.Last_Name,
                    s.Department,
                    dc.Checkin_Date,
                    dc.Mood_Score,
                    dc.Sleep_Hours,
                    dc.Stress_Level,
                    dc.Daily_Severity_Score,
                    dc.Day_Status,
                    dc.Calendar_Color,
                    dc.Mood_Severity,
                    dc.Stress_Severity,
                    dc.Sleep_Severity
                                FROM Students s
                LEFT JOIN Daily_Checkins dc ON s.Student_Arid_No = dc.Student_Arid_No
                LEFT JOIN (
                    SELECT Student_Arid_No, MAX(Checkin_Date) as MaxDate
                    FROM Daily_Checkins
                    GROUP BY Student_Arid_No
                ) latest ON dc.Student_Arid_No = latest.Student_Arid_No 
                         AND dc.Checkin_Date = latest.MaxDate
                               WHERE s.Advisor_ID = :advisor_id
                  AND (dc.Checkin_Date IS NOT NULL OR EXISTS (
                      SELECT 1 FROM Diagnosis_Results dr3
                      WHERE dr3.Student_Arid_No = s.Student_Arid_No
                      AND dr3.Severity_Label = 'High'
                  ))
                  AND (
                      -- LOWERED THRESHOLD: 30 instead of 60
                      dc.Daily_Severity_Score >= 30
                      OR dc.Day_Status = 'Critical'
                      OR dc.Mood_Score <= 3        -- Very low mood
                      OR dc.Stress_Level >= 7      -- Very high stress
                      OR dc.Sleep_Hours <= 4       -- Severe sleep deprivation
                      -- Also include if latest diagnosis is High severity
                      OR EXISTS (
                          SELECT 1 FROM Diagnosis_Results dr2
                          WHERE dr2.Student_Arid_No = s.Student_Arid_No
                          AND dr2.Severity_Label = 'High'
                          AND dr2.Session_Number = (
                              SELECT MAX(Session_Number) FROM Diagnosis_Results 
                              WHERE Student_Arid_No = s.Student_Arid_No
                          )
                      )
                  )
                ORDER BY dc.Daily_Severity_Score DESC, dc.Checkin_Date DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        reports = []
        for row in result.fetchall():
            daily_severity = float(row[8]) if row[8] else 0
            mood_score = float(row[5]) if row[5] else 0
            stress_level = float(row[7]) if row[7] else 0
            sleep_hours = float(row[6]) if row[6] else 0
            
            # Determine WHY this student is critical (for frontend display)
            critical_reasons = []
            if daily_severity >= 30:
                critical_reasons.append(f'Severity: {daily_severity:.1f}%')
            if mood_score <= 3:
                critical_reasons.append(f'Low Mood: {mood_score}/10')
            if stress_level >= 7:
                critical_reasons.append(f'High Stress: {stress_level}/10')
            if sleep_hours <= 4:
                critical_reasons.append(f'Poor Sleep: {sleep_hours}h')
            
            reports.append({
                'arid_no': row[0],
                'student_name': f"{row[1]} {row[2]}",
                'department': row[3],
                'checkin_date': row[4].isoformat() if row[4] else None,
                'mood_score': mood_score,
                'sleep_hours': sleep_hours,
                'stress_level': stress_level,
                'daily_severity_score': daily_severity,
                'day_status': row[9],
                'calendar_color': row[10],
                'mood_severity': float(row[11]) if row[11] else 0,
                'stress_severity': float(row[12]) if row[12] else 0,
                'sleep_severity': float(row[13]) if row[13] else 0,
                'is_critical_today': True,
                'is_high_risk': True,
                'critical_reasons': critical_reasons  # NEW: Show why they're critical
            })
        
        return jsonify({
            'success': True,
            'reports': reports,
            'total_reports': len(reports),
            'critical_count': len(reports),
            'mode': 'critical',
            'threshold_used': 30  # NEW: Tell frontend what threshold was used
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Critical Reports Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500