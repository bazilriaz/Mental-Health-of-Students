# ============================================================================
# BACKEND API - Session Feedback & Professional Schedule
# Add these routes to your Flask app
# ============================================================================

from flask import Blueprint, request, jsonify
from datetime import datetime, timedelta
from sqlalchemy import text  # ← ADDED for SQLAlchemy 2.x
from config import db
import traceback

session_feedback_bp = Blueprint('session_feedback', __name__)

# ============================================================================
# 1. SESSION FEEDBACK APIs
# ============================================================================

@session_feedback_bp.route('/api/session-feedback', methods=['POST'])
def create_session_feedback():
    """Psychologist writes feedback after completing a session"""
    data = request.json

    try:
        db.session.execute(text("""
            INSERT INTO dbo.Session_Feedback (
                External_Ref_ID, Professional_ID, Student_ARID_No,
                Session_Date, Session_Type, Feedback_Text,
                Student_Progress, Diagnosis_Notes, Recommendations,
                Medication_Notes, Follow_Up_Required, Follow_Up_Date,
                Is_Shared_With_Advisor, Is_Shared_With_Other_Pros
            ) VALUES (:external_ref_id, :professional_id, :student_arid_no,
                :session_date, :session_type, :feedback_text,
                :student_progress, :diagnosis_notes, :recommendations,
                :medication_notes, :follow_up_required, :follow_up_date,
                :is_shared_with_advisor, :is_shared_with_other_pros)
        """), {
            'external_ref_id': data['external_ref_id'],
            'professional_id': data['professional_id'],
            'student_arid_no': data['student_arid_no'],
            'session_date': data.get('session_date', datetime.now()),
            'session_type': data.get('session_type', 'External'),
            'feedback_text': data['feedback_text'],
            'student_progress': data.get('student_progress', 'Stable'),
            'diagnosis_notes': data.get('diagnosis_notes'),
            'recommendations': data.get('recommendations'),
            'medication_notes': data.get('medication_notes'),
            'follow_up_required': data.get('follow_up_required', False),
            'follow_up_date': data.get('follow_up_date'),
            'is_shared_with_advisor': data.get('is_shared_with_advisor', True),
            'is_shared_with_other_pros': data.get('is_shared_with_other_pros', True)
        })

        db.session.commit()

        db.session.execute(text("""
            UPDATE dbo.External_Referrals 
            SET Status = 'Completed', 
                Appointment_Status = 'Completed',
                Updated_At = GETDATE()
            WHERE External_Ref_ID = :external_ref_id
        """), {'external_ref_id': data['external_ref_id']})
        db.session.commit()

        return jsonify({'success': True, 'message': 'Session feedback saved successfully'}), 201

    except Exception as e:
        traceback.print_exc()
        db.session.rollback()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/session-feedback/student/<student_arid_no>', methods=['GET'])
def get_student_feedback_history(student_arid_no):
    """Get all feedback for a student - visible to advisors and other psychologists"""
    user_role = request.args.get('role', 'advisor')
    user_id = request.args.get('user_id')

    try:
        query = """
            SELECT 
                sf.Feedback_ID,
                sf.External_Ref_ID,
                sf.Professional_ID,
                mhp.Full_Name as Psychologist_Name,
                mhp.Designation,
                sf.Student_ARID_No,
                sf.Session_Date,
                sf.Session_Type,
                sf.Feedback_Text,
                sf.Student_Progress,
                sf.Diagnosis_Notes,
                sf.Recommendations,
                sf.Medication_Notes,
                sf.Follow_Up_Required,
                sf.Follow_Up_Date,
                sf.Created_At,
                sf.Updated_At,
                er.Issue_Category,
                er.Urgency_Level
            FROM dbo.Session_Feedback sf
            JOIN dbo.Mental_Health_Professionals mhp 
                ON sf.Professional_ID = mhp.Professional_ID
            LEFT JOIN dbo.External_Referrals er 
                ON sf.External_Ref_ID = er.External_Ref_ID
            WHERE sf.Student_ARID_No = :student_arid_no
        """

        if user_role == 'professional':
            query += " AND (sf.Professional_ID = :user_id OR sf.Is_Shared_With_Other_Pros = 1)"
            result = db.session.execute(text(query + " ORDER BY sf.Session_Date DESC"), {
                'student_arid_no': student_arid_no,
                'user_id': user_id
            })
        elif user_role == 'advisor':
            query += " AND sf.Is_Shared_With_Advisor = 1"
            result = db.session.execute(text(query + " ORDER BY sf.Session_Date DESC"), {
                'student_arid_no': student_arid_no
            })
        else:
            result = db.session.execute(text(query + " ORDER BY sf.Session_Date DESC"), {
                'student_arid_no': student_arid_no
            })

        columns = result.keys()
        feedback_list = [dict(zip(columns, row)) for row in result.fetchall()]

        for feedback in feedback_list:
            for key in ['Session_Date', 'Follow_Up_Date', 'Created_At', 'Updated_At']:
                if feedback.get(key):
                    feedback[key] = feedback[key].isoformat() if hasattr(feedback[key], 'isoformat') else str(feedback[key])

        return jsonify({
            'success': True,
            'feedback_history': feedback_list,
            'count': len(feedback_list)
        })

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/session-feedback/<int:feedback_id>', methods=['GET'])
def get_single_feedback(feedback_id):
    """Get specific feedback details"""
    try:
        result = db.session.execute(text("""
            SELECT 
                sf.*,
                mhp.Full_Name as Psychologist_Name,
                mhp.Designation,
                s.First_Name + ' ' + s.Last_Name as Student_Name
            FROM dbo.Session_Feedback sf
            JOIN dbo.Mental_Health_Professionals mhp ON sf.Professional_ID = mhp.Professional_ID
            JOIN dbo.Students s ON sf.Student_ARID_No = s.Student_Arid_No
            WHERE sf.Feedback_ID = :feedback_id
        """), {'feedback_id': feedback_id})

        row = result.fetchone()
        if not row:
            return jsonify({'success': False, 'message': 'Feedback not found'}), 404

        columns = result.keys()
        feedback = dict(zip(columns, row))

        for key in ['Session_Date', 'Follow_Up_Date', 'Created_At', 'Updated_At']:
            if feedback.get(key):
                feedback[key] = feedback[key].isoformat() if hasattr(feedback[key], 'isoformat') else str(feedback[key])

        return jsonify({'success': True, 'feedback': feedback})

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/session-feedback/<int:feedback_id>', methods=['PUT'])
def update_session_feedback(feedback_id):
    """Update existing feedback (only by the psychologist who wrote it)"""
    data = request.json
    professional_id = data.get('professional_id')

    try:
        result = db.session.execute(text("SELECT Professional_ID FROM dbo.Session_Feedback WHERE Feedback_ID = :feedback_id"), {
            'feedback_id': feedback_id
        })
        row = result.fetchone()
        if not row or row[0] != professional_id:
            return jsonify({'success': False, 'message': 'Unauthorized'}), 403

        db.session.execute(text("""
            UPDATE dbo.Session_Feedback SET
                Feedback_Text = :feedback_text,
                Student_Progress = :student_progress,
                Diagnosis_Notes = :diagnosis_notes,
                Recommendations = :recommendations,
                Medication_Notes = :medication_notes,
                Follow_Up_Required = :follow_up_required,
                Follow_Up_Date = :follow_up_date,
                Is_Shared_With_Advisor = :is_shared_with_advisor,
                Is_Shared_With_Other_Pros = :is_shared_with_other_pros,
                Updated_At = GETDATE()
            WHERE Feedback_ID = :feedback_id
        """), {
            'feedback_text': data.get('feedback_text'),
            'student_progress': data.get('student_progress'),
            'diagnosis_notes': data.get('diagnosis_notes'),
            'recommendations': data.get('recommendations'),
            'medication_notes': data.get('medication_notes'),
            'follow_up_required': data.get('follow_up_required'),
            'follow_up_date': data.get('follow_up_date'),
            'is_shared_with_advisor': data.get('is_shared_with_advisor', True),
            'is_shared_with_other_pros': data.get('is_shared_with_other_pros', True),
            'feedback_id': feedback_id
        })

        db.session.commit()
        return jsonify({'success': True, 'message': 'Feedback updated'})

    except Exception as e:
        traceback.print_exc()
        db.session.rollback()
        return jsonify({'success': False, 'error': str(e)}), 500


# ============================================================================
# 2. PROFESSIONAL SCHEDULE / CALENDAR APIs
# ============================================================================

@session_feedback_bp.route('/api/professional/schedule/<int:professional_id>', methods=['GET'])
def get_professional_schedule(professional_id):
    """Get schedule for calendar view - booked and available slots"""
    start_date = request.args.get('start_date')
    end_date = request.args.get('end_date')

    try:
        query = """
            SELECT 
                ps.Schedule_ID,
                ps.Professional_ID,
                ps.Slot_Date,
                ps.Start_Time,
                ps.End_Time,
                ps.Slot_Type,
                ps.External_Ref_ID,
                ps.Student_ARID_No,
                ps.Session_Notes,
                ps.Recurring_Weekly,
                ps.Recurring_Until,
                s.First_Name + ' ' + s.Last_Name as Student_Name,
                er.Issue_Category,
                er.Urgency_Level,
                er.Appointment_Status
            FROM dbo.Professional_Schedule ps
            LEFT JOIN dbo.Students s ON ps.Student_ARID_No = s.Student_Arid_No
            LEFT JOIN dbo.External_Referrals er ON ps.External_Ref_ID = er.External_Ref_ID
            WHERE ps.Professional_ID = :professional_id
        """
        params = {'professional_id': professional_id}

        if start_date and end_date:
            query += " AND ps.Slot_Date BETWEEN :start_date AND :end_date"
            params['start_date'] = start_date
            params['end_date'] = end_date

        query += " ORDER BY ps.Slot_Date, ps.Start_Time"

        result = db.session.execute(text(query), params)  # ← FIXED: wrapped with text()
        columns = result.keys()
        slots = [dict(zip(columns, row)) for row in result.fetchall()]

        for slot in slots:
            if slot.get('Slot_Date'):
                slot['Slot_Date'] = slot['Slot_Date'].isoformat() if hasattr(slot['Slot_Date'], 'isoformat') else str(slot['Slot_Date'])
            if slot.get('Start_Time'):
                slot['Start_Time'] = str(slot['Start_Time'])[:5]
            if slot.get('End_Time'):
                slot['End_Time'] = str(slot['End_Time'])[:5]
            if slot.get('Recurring_Until'):
                slot['Recurring_Until'] = slot['Recurring_Until'].isoformat() if hasattr(slot['Recurring_Until'], 'isoformat') else str(slot['Recurring_Until'])

        schedule_by_date = {}
        for slot in slots:
            date_key = slot['Slot_Date'][:10] if isinstance(slot['Slot_Date'], str) else str(slot['Slot_Date'])[:10]
            if date_key not in schedule_by_date:
                schedule_by_date[date_key] = []
            schedule_by_date[date_key].append(slot)

        return jsonify({
            'success': True,
            'slots': slots,
            'schedule_by_date': schedule_by_date,
            'stats': {
                'total_slots': len(slots),
                'booked': len([s for s in slots if s['Slot_Type'] == 'Booked']),
                'available': len([s for s in slots if s['Slot_Type'] == 'Available']),
                'completed': len([s for s in slots if s['Slot_Type'] == 'Completed']),
                'cancelled': len([s for s in slots if s['Slot_Type'] == 'Cancelled'])
            }
        })

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/professional/schedule', methods=['POST'])
def create_schedule_slot():
    """Psychologist creates availability slots"""
    data = request.json

    try:
        result = db.session.execute(text("""
            SELECT COUNT(*) FROM dbo.Professional_Schedule
            WHERE Professional_ID = :professional_id AND Slot_Date = :slot_date 
            AND Start_Time = :start_time AND Slot_Type != 'Cancelled'
        """), {
            'professional_id': data['professional_id'],
            'slot_date': data['slot_date'],
            'start_time': data['start_time']
        })

        if result.fetchone()[0] > 0:
            return jsonify({'success': False, 'message': 'Slot already exists'}), 409

        db.session.execute(text("""
            INSERT INTO dbo.Professional_Schedule (
                Professional_ID, Slot_Date, Start_Time, End_Time,
                Slot_Type, Recurring_Weekly, Recurring_Until, Session_Notes
            ) VALUES (:professional_id, :slot_date, :start_time, :end_time,
                :slot_type, :recurring_weekly, :recurring_until, :session_notes)
        """), {
            'professional_id': data['professional_id'],
            'slot_date': data['slot_date'],
            'start_time': data['start_time'],
            'end_time': data['end_time'],
            'slot_type': data.get('slot_type', 'Available'),
            'recurring_weekly': data.get('recurring_weekly', False),
            'recurring_until': data.get('recurring_until'),
            'session_notes': data.get('session_notes')
        })

        db.session.commit()

        if data.get('recurring_weekly') and data.get('recurring_until'):
            create_recurring_slots(data)

        return jsonify({'success': True, 'message': 'Schedule slot created'}), 201

    except Exception as e:
        traceback.print_exc()
        db.session.rollback()
        return jsonify({'success': False, 'error': str(e)}), 500


def create_recurring_slots(data):
    """Helper to create recurring weekly slots"""
    start = datetime.strptime(data['slot_date'], '%Y-%m-%d').date()
    end = datetime.strptime(data['recurring_until'], '%Y-%m-%d').date()
    current = start + timedelta(weeks=1)

    while current <= end:
        try:
            db.session.execute(text("""
                INSERT INTO dbo.Professional_Schedule (
                    Professional_ID, Slot_Date, Start_Time, End_Time,
                    Slot_Type, Recurring_Weekly, Recurring_Until, Session_Notes
                ) VALUES (:professional_id, :slot_date, :start_time, :end_time,
                    :slot_type, :recurring_weekly, :recurring_until, :session_notes)
            """), {
                'professional_id': data['professional_id'],
                'slot_date': current.strftime('%Y-%m-%d'),
                'start_time': data['start_time'],
                'end_time': data['end_time'],
                'slot_type': 'Available',
                'recurring_weekly': True,
                'recurring_until': data['recurring_until'],
                'session_notes': data.get('session_notes')
            })
        except:
            pass
        current += timedelta(weeks=1)

    db.session.commit()


@session_feedback_bp.route('/api/professional/schedule/<int:schedule_id>', methods=['PUT'])
def update_schedule_slot(schedule_id):
    """Update slot - book it or change status"""
    data = request.json

    try:
        update_fields = []
        params = {'schedule_id': schedule_id}

        if 'slot_type' in data:
            update_fields.append("Slot_Type = :slot_type")
            params['slot_type'] = data['slot_type']
        if 'external_ref_id' in data:
            update_fields.append("External_Ref_ID = :external_ref_id")
            params['external_ref_id'] = data['external_ref_id']
        if 'student_arid_no' in data:
            update_fields.append("Student_ARID_No = :student_arid_no")
            params['student_arid_no'] = data['student_arid_no']
        if 'session_notes' in data:
            update_fields.append("Session_Notes = :session_notes")
            params['session_notes'] = data['session_notes']

        update_fields.append("Updated_At = GETDATE()")

        query = f"UPDATE dbo.Professional_Schedule SET {', '.join(update_fields)} WHERE Schedule_ID = :schedule_id"
        db.session.execute(text(query), params)  # ← FIXED: wrapped with text()
        db.session.commit()

        return jsonify({'success': True, 'message': 'Schedule updated'})

    except Exception as e:
        traceback.print_exc()
        db.session.rollback()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/professional/schedule/<int:schedule_id>', methods=['DELETE'])
def delete_schedule_slot(schedule_id):
    """Delete or cancel a slot"""
    try:
        db.session.execute(text("DELETE FROM dbo.Professional_Schedule WHERE Schedule_ID = :schedule_id"), {
            'schedule_id': schedule_id
        })
        db.session.commit()
        return jsonify({'success': True, 'message': 'Slot removed'})
    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/professional/available-slots/<int:professional_id>', methods=['GET'])
def get_available_slots(professional_id):
    """Get available slots for booking (used by advisors when referring)"""
    date_from = request.args.get('from_date', datetime.now().strftime('%Y-%m-%d'))
    date_to = request.args.get('to_date', (datetime.now() + timedelta(days=30)).strftime('%Y-%m-%d'))

    try:
        result = db.session.execute(text("""
            SELECT 
                Schedule_ID, Slot_Date, Start_Time, End_Time, Session_Notes
            FROM dbo.Professional_Schedule
            WHERE Professional_ID = :professional_id 
                AND Slot_Type = 'Available'
                AND Slot_Date BETWEEN :date_from AND :date_to
            ORDER BY Slot_Date, Start_Time
        """), {
            'professional_id': professional_id,
            'date_from': date_from,
            'date_to': date_to
        })

        columns = result.keys()
        slots = []
        for row in result.fetchall():
            slot = dict(zip(columns, row))
            slot['Slot_Date'] = slot['Slot_Date'].isoformat() if hasattr(slot['Slot_Date'], 'isoformat') else str(slot['Slot_Date'])
            slot['Start_Time'] = str(slot['Start_Time'])[:5]
            slot['End_Time'] = str(slot['End_Time'])[:5]
            slots.append(slot)

        return jsonify({'success': True, 'available_slots': slots})

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


@session_feedback_bp.route('/api/external-referrals/<int:ref_id>/book-slot', methods=['POST'])
def book_slot_for_referral(ref_id):
    """Book a specific slot when student confirms"""
    data = request.json
    schedule_id = data.get('schedule_id')

    try:
        result = db.session.execute(text("""
            SELECT Student_ARID_No, Professional_ID FROM dbo.External_Referrals 
            WHERE External_Ref_ID = :ref_id
        """), {'ref_id': ref_id})
        row = result.fetchone()
        if not row:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404

        student_arid, prof_id = row

        db.session.execute(text("""
            UPDATE dbo.Professional_Schedule SET
                Slot_Type = 'Booked',
                External_Ref_ID = :ref_id,
                Student_ARID_No = :student_arid,
                Updated_At = GETDATE()
            WHERE Schedule_ID = :schedule_id AND Professional_ID = :prof_id
        """), {
            'ref_id': ref_id,
            'student_arid': student_arid,
            'schedule_id': schedule_id,
            'prof_id': prof_id
        })

        result = db.session.execute(text("""
            SELECT Slot_Date, Start_Time FROM dbo.Professional_Schedule WHERE Schedule_ID = :schedule_id
        """), {'schedule_id': schedule_id})
        slot_row = result.fetchone()

        if slot_row:
            final_date = datetime.combine(slot_row[0], slot_row[1])
            db.session.execute(text("""
                UPDATE dbo.External_Referrals SET
                    Final_Session_Date = :final_date,
                    Status = 'Confirmed',
                    Appointment_Status = 'Confirmed',
                    Updated_At = GETDATE()
                WHERE External_Ref_ID = :ref_id
            """), {
                'final_date': final_date,
                'ref_id': ref_id
            })

        db.session.commit()
        return jsonify({'success': True, 'message': 'Slot booked successfully'})

    except Exception as e:
        traceback.print_exc()
        db.session.rollback()
        return jsonify({'success': False, 'error': str(e)}), 500