from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
import traceback

student_card_bp = Blueprint('student_card', __name__)

# ============================================================================
# GET COMPLETE STUDENT CARD DATA
# ============================================================================
@student_card_bp.route('/api/student-card/<string:student_arid>', methods=['GET'])
def get_student_card(student_arid):
    """Get complete student data for Admin/Advisor/Psychologist view"""
    try:
        data = {
            'student_info': _get_student_info(student_arid),
            'mental_health_status': _get_mental_health_status(student_arid),
            'daily_checkins': _get_daily_checkins(student_arid),
            'daily_answers': _get_daily_answers(student_arid),
            'weekly_checkins': _get_weekly_checkins(student_arid),
            'diagnosis_results': _get_diagnosis_results(student_arid),
            'assigned_remedies': _get_assigned_remedies(student_arid),
            'question_attempts': _get_question_attempts(student_arid),
            'external_referrals': _get_external_referrals(student_arid),
            'advisor_appointments': _get_advisor_appointments(student_arid),
            'advisor_referrals': _get_advisor_referrals(student_arid),
            'recovery_tracking': _get_recovery_tracking(student_arid),
        }
        return jsonify({'success': True, 'data': data})

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'message': str(e)}), 500


def _get_student_info(arid):
    query = text("""
        SELECT s.*, a.Full_Name as Advisor_Name
        FROM dbo.Students s
        LEFT JOIN dbo.Advisors a ON CAST(s.Advisor_ID AS INT) = a.Advisor_ID
        WHERE s.Student_Arid_No = :arid
    """)
    result = db.session.execute(query, {'arid': arid})
    row = result.fetchone()
    if not row:
        return None
    info = dict(zip(result.keys(), row))
    # Format dates
    for key in ['Created_At', 'DOB']:
        if info.get(key) and hasattr(info[key], 'isoformat'):
            info[key] = info[key].isoformat()
    return info


def _get_mental_health_status(arid):
    query = text("""
        SELECT TOP 1 * FROM dbo.Diagnosis_Results
        WHERE Student_Arid_No = :arid
        ORDER BY Date_Taken DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    row = result.fetchone()
    if not row:
        return None
    status = dict(zip(result.keys(), row))
    for key in ['Date_Taken', 'Last_Daily_Checkin']:
        if status.get(key) and hasattr(status[key], 'isoformat'):
            status[key] = status[key].isoformat()
    return status


def _get_daily_checkins(arid):
    query = text("""
        SELECT * FROM dbo.Daily_Checkins
        WHERE Student_Arid_No = :arid
        ORDER BY Checkin_Date DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    checkins = []
    for row in rows:
        c = dict(zip(result.keys(), row))
        for key in ['Checkin_Date', 'Assignment_Due_Date', 'Checkin_Day']:
            if c.get(key) and hasattr(c[key], 'isoformat'):
                c[key] = c[key].isoformat()
        checkins.append(c)
    return checkins


def _get_daily_answers(arid):
    query = text("""
        SELECT sda.*, dqb.Question_Text
        FROM dbo.Student_Daily_Answers sda
        JOIN dbo.Daily_Question_Bank dqb ON sda.D_Question_ID = dqb.D_Question_ID
        WHERE sda.Student_ARID = :arid
        ORDER BY sda.Answered_At DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    answers = []
    for row in rows:
        a = dict(zip(result.keys(), row))
        if a.get('Answered_At') and hasattr(a['Answered_At'], 'isoformat'):
            a['Answered_At'] = a['Answered_At'].isoformat()
        answers.append(a)
    return answers


def _get_weekly_checkins(arid):
    query = text("""
        SELECT * FROM dbo.Weekly_Checkins
        WHERE Student_Arid_No = :arid
        ORDER BY Week_Start_Date DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    checkins = []
    for row in rows:
        w = dict(zip(result.keys(), row))
        for key in ['Week_Start_Date']:
            if w.get(key) and hasattr(w[key], 'isoformat'):
                w[key] = w[key].isoformat()
        checkins.append(w)
    return checkins


def _get_diagnosis_results(arid):
    query = text("""
        SELECT * FROM dbo.Diagnosis_Results
        WHERE Student_Arid_No = :arid
        ORDER BY Date_Taken DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    results = []
    for row in rows:
        d = dict(zip(result.keys(), row))
        if d.get('Date_Taken') and hasattr(d['Date_Taken'], 'isoformat'):
            d['Date_Taken'] = d['Date_Taken'].isoformat()
        results.append(d)
    return results


def _get_assigned_remedies(arid):
    query = text("""
        SELECT 
            sra.Assignment_ID,
            sra.Result_ID,
            sra.Remedy_ID,
            sra.Date_Assigned,
            sra.Status,
            sra.Completion_Date,
            sra.Notes,
            rl.Title as Remedy_Title,
            rl.Description as Remedy_Description,
            rl.Remedy_Type,
            rl.Target_Disease,
            rl.Duration_Minutes,
            rl.Resource_Link
        FROM dbo.Student_Remedy_Assignment sra
        JOIN dbo.Remedy_Library rl ON sra.Remedy_ID = rl.Remedy_ID
        JOIN dbo.Diagnosis_Results dr ON sra.Result_ID = dr.Result_ID
        WHERE dr.Student_Arid_No = :arid
        ORDER BY sra.Date_Assigned DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    remedies = []
    for row in rows:
        r = dict(zip(result.keys(), row))
        for key in ['Date_Assigned', 'Completion_Date']:
            if r.get(key) and hasattr(r[key], 'isoformat'):
                r[key] = r[key].isoformat()
        remedies.append(r)
    return remedies


def _get_question_attempts(arid):
    query = text("""
        SELECT 
            sr.*,
            qb.Question_Text,
            qb.Question_Type,
            qb.Category_ID,
            qb.Target_Disease,
            qb.Question_Weight,
            qb.Is_Critical
        FROM dbo.Student_Responses sr
        JOIN dbo.Question_Bank qb ON sr.Question_ID = qb.Question_ID
        WHERE sr.Student_Arid_No = :arid
        ORDER BY sr.Response_Date DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    attempts = []
    for row in rows:
        a = dict(zip(result.keys(), row))
        if a.get('Response_Date') and hasattr(a['Response_Date'], 'isoformat'):
            a['Response_Date'] = a['Response_Date'].isoformat()
        attempts.append(a)
    return attempts


def _get_external_referrals(arid):
    query = text("""
        SELECT 
            er.*,
            mhp.Full_Name as Professional_Name,
            mhp.Designation as Professional_Designation,
            mhp.Clinic_Name
        FROM dbo.External_Referrals er
        JOIN dbo.Mental_Health_Professionals mhp ON er.Professional_ID = mhp.Professional_ID
        WHERE er.Student_Arid_No = :arid
        ORDER BY er.Created_At DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    referrals = []
    for row in rows:
        r = dict(zip(result.keys(), row))
        for key in ['Created_At', 'Preferred_Date_Start', 'Preferred_Date_End', 
                    'Professional_Proposed_Date', 'Final_Session_Date', 'Proposed_DateTime',
                    'Confirmed_At', 'Student_Preferred_Date', 'Reschedule_Requested_At',
                    'Cancelled_At', 'Updated_At']:
            if r.get(key) and hasattr(r[key], 'isoformat'):
                r[key] = r[key].isoformat()
        referrals.append(r)
    return referrals


def _get_advisor_appointments(arid):
    query = text("""
        SELECT 
            aa.*,
            a.Full_Name as Advisor_Name
        FROM dbo.Advisor_Appointments aa
        JOIN dbo.Advisors a ON aa.Advisor_ID = a.Advisor_ID
        WHERE aa.Student_Arid_No = :arid
        ORDER BY aa.Appointment_Date DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    appointments = []
    for row in rows:
        ap = dict(zip(result.keys(), row))
        for key in ['Appointment_Date', 'Created_At']:
            if ap.get(key) and hasattr(ap[key], 'isoformat'):
                ap[key] = ap[key].isoformat()
        appointments.append(ap)
    return appointments


def _get_advisor_referrals(arid):
    query = text("""
        SELECT 
            ar.*,
            a.Full_Name as Advisor_Name
        FROM dbo.Advisor_Referrals ar
        JOIN dbo.Advisors a ON ar.Advisor_ID = a.Advisor_ID
        WHERE ar.Student_Arid_No = :arid
        ORDER BY ar.Referral_Date DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    referrals = []
    for row in rows:
        r = dict(zip(result.keys(), row))
        for key in ['Referral_Date', 'Session_Date', 'Created_At']:
            if r.get(key) and hasattr(r[key], 'isoformat'):
                r[key] = r[key].isoformat()
        referrals.append(r)
    return referrals


def _get_recovery_tracking(arid):
    query = text("""
        SELECT * FROM dbo.Recovery_Tracking
        WHERE Student_Arid_No = :arid
        ORDER BY Week_Number DESC
    """)
    result = db.session.execute(query, {'arid': arid})
    rows = result.fetchall()
    tracking = []
    for row in rows:
        t = dict(zip(result.keys(), row))
        for key in ['Week_Start_Date', 'Week_End_Date', 'Created_At']:
            if t.get(key) and hasattr(t[key], 'isoformat'):
                t[key] = t[key].isoformat()
        tracking.append(t)
    return tracking