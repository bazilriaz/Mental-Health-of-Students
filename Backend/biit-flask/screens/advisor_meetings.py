from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
from screens.notifications import create_notification 
from datetime import datetime, timedelta
from screens.external_referrals import external_referrals_bp  # Add this import

advisor_meetings_bp = Blueprint('advisor_meetings', __name__)

# ============================================================================
# APPOINTMENT MANAGEMENT
# ============================================================================

@advisor_meetings_bp.route('/advisor/appointments/<int:advisor_id>', methods=['GET'])
def get_advisor_appointments(advisor_id):
    """Get all appointments for an advisor"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    a.Appointment_ID,
                    a.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Department,
                    a.Appointment_Date,
                    a.Duration_Minutes,
                    a.Status,
                    a.Notes,
                    a.Student_Concerns,
                    a.Created_At,
                    -- Latest mental health status
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent,
                    dr.Session_Number
                FROM Advisor_Appointments a
                JOIN Students s ON a.Student_Arid_No = s.Student_Arid_No
                LEFT JOIN (
                    SELECT Student_Arid_No, Severity_Label, 
                           Final_Stress_Percent, Final_Anxiety_Percent, 
                           Final_Depression_Percent, Session_Number,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON a.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE a.Advisor_ID = :advisor_id
                ORDER BY 
                    CASE a.Status 
                        WHEN 'Scheduled' THEN 0 
                        WHEN 'Pending' THEN 1 
                        WHEN 'Completed' THEN 2 
                        ELSE 3 
                    END,
                    a.Appointment_Date DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        appointments = []
        for row in result.fetchall():
            appointments.append({
                'appointment_id': row[0],
                'student_arid_no': row[1],
                'student_name': row[2],
                'department': row[3],
                'appointment_date': row[4].isoformat() if row[4] else None,
                'duration_minutes': row[5],
                'status': row[6],
                'notes': row[7],
                'student_concerns': row[8],
                'created_at': row[9].isoformat() if row[9] else None,
                'mental_health_status': {
                    'severity': row[10],
                    'stress_percent': float(row[11]) if row[11] else 0,
                    'anxiety_percent': float(row[12]) if row[12] else 0,
                    'depression_percent': float(row[13]) if row[13] else 0,
                    'session_number': row[14]
                }
            })
        
        return jsonify({
            'success': True,
            'appointments': appointments,
            'upcoming_count': sum(1 for a in appointments if a['status'] in ['Scheduled', 'Pending']),
            'completed_count': sum(1 for a in appointments if a['status'] == 'Completed')
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Appointments Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/appointments/schedule', methods=['POST'])
def schedule_appointment():
    """Schedule a new appointment between advisor and student"""
    try:
        data = request.get_json()
        
        student_arid_no = data.get('student_arid_no')
        advisor_id = data.get('advisor_id')
        appointment_date = data.get('appointment_date')
        duration_minutes = data.get('duration_minutes', 30)
        notes = data.get('notes', '')
        student_concerns = data.get('student_concerns', '')
        
        if not all([student_arid_no, advisor_id, appointment_date]):
            return jsonify({
                'success': False,
                'message': 'Student ARID, Advisor ID, and Appointment Date are required'
            }), 400
        
        # Check for scheduling conflicts
        conflict_check = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Advisor_Appointments
                WHERE Advisor_ID = :advisor_id
                AND Appointment_Date BETWEEN :start_time AND :end_time
                AND Status IN ('Scheduled', 'Pending')
            """),
            {
                'advisor_id': advisor_id,
                'start_time': appointment_date,
                'end_time': datetime.fromisoformat(appointment_date.replace('Z', '+00:00')) + timedelta(minutes=duration_minutes)
            }
        ).scalar()
        
        if conflict_check > 0:
            return jsonify({
                'success': False,
                'message': 'Time slot conflicts with existing appointment'
            }), 409
        
        # Insert new appointment and get the ID
        result = db.session.execute(
            text("""
                INSERT INTO Advisor_Appointments 
                (Student_Arid_No, Advisor_ID, Appointment_Date, Duration_Minutes, 
                 Status, Notes, Student_Concerns, Created_At)
                OUTPUT INSERTED.Appointment_ID
                VALUES 
                (:student_arid, :advisor_id, :appointment_date, :duration,
                 'Scheduled', :notes, :concerns, GETDATE())
            """),
            {
                'student_arid': student_arid_no,
                'advisor_id': advisor_id,
                'appointment_date': appointment_date,
                'duration': duration_minutes,
                'notes': notes,
                'concerns': student_concerns
            }
        )
        
        appointment_id = result.scalar()
        db.session.commit()
        
        # ✅ SEND NOTIFICATION TO STUDENT
        advisor_result = db.session.execute(
            text("SELECT Full_Name, Office_Location FROM Advisors WHERE Advisor_ID = :id"),
            {'id': advisor_id}
        ).fetchone()
        
        advisor_name = advisor_result[0] if advisor_result else 'Your Advisor'
        office_location = advisor_result[1] if advisor_result and advisor_result[1] else 'Office'
        
        try:
            appt_datetime = datetime.fromisoformat(appointment_date.replace('Z', '+00:00'))
            formatted_date = appt_datetime.strftime('%A, %B %d at %I:%M %p')
        except:
            formatted_date = appointment_date
        
        location_info = notes if notes and len(notes) < 100 else office_location
        
        notification_sent = create_notification(
            student_arid_no=student_arid_no,
            notification_type='Meeting_Scheduled',
            title='📅 Meeting Scheduled with Advisor',
            message=f'{advisor_name} has scheduled a {duration_minutes}-minute meeting with you on {formatted_date}. '
                   f'Location: {location_info}. Please be on time and bring any relevant documents.',
            related_id=appointment_id
        )
        
        return jsonify({
            'success': True,
            'message': 'Appointment scheduled successfully',
            'appointment_id': appointment_id,
            'notification_sent': notification_sent
        }), 201
        
    except Exception as e:
        import traceback
        print(f"[Schedule Appointment Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/appointments/<int:appointment_id>/update', methods=['POST'])
def update_appointment(appointment_id):
    """Update appointment status or notes"""
    try:
        data = request.get_json()
        status = data.get('status')
        notes = data.get('notes')
        
        current = db.session.execute(
            text("""
                SELECT a.Student_Arid_No, a.Status, a.Appointment_Date, a.Duration_Minutes,
                       adv.Full_Name
                FROM Advisor_Appointments a
                JOIN Advisors adv ON a.Advisor_ID = adv.Advisor_ID
                WHERE a.Appointment_ID = :id
            """),
            {'id': appointment_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Appointment not found'}), 404
        
        student_arid = current[0]
        old_status = current[1]
        appointment_date = current[2]
        advisor_name = current[4]
        
        update_fields = []
        params = {'appointment_id': appointment_id}
        
        if status:
            update_fields.append("Status = :status")
            params['status'] = status
        
        if notes is not None:
            update_fields.append("Notes = :notes")
            params['notes'] = notes
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"UPDATE Advisor_Appointments SET {', '.join(update_fields)} WHERE Appointment_ID = :appointment_id"
        
        db.session.execute(text(query), params)
        db.session.commit()
        
        # ✅ SEND NOTIFICATION BASED ON STATUS CHANGE
        if status and status != old_status:
            formatted_date = appointment_date.strftime('%A, %B %d at %I:%M %p') if appointment_date else 'the scheduled time'
            
            if status == 'Cancelled':
                create_notification(
                    student_arid_no=student_arid,
                    notification_type='Meeting_Cancelled',
                    title='❌ Meeting Cancelled',
                    message=f'Your meeting with {advisor_name} on {formatted_date} has been cancelled. '
                           f'Please contact your advisor to reschedule if needed.',
                    related_id=appointment_id
                )
            elif status == 'Rescheduled':
                create_notification(
                    student_arid_no=student_arid,
                    notification_type='Meeting_Rescheduled',
                    title='🔄 Meeting Rescheduled',
                    message=f'Your meeting with {advisor_name} has been rescheduled to {formatted_date}. '
                           f'Please check your appointments for the new time.',
                    related_id=appointment_id
                )
            elif status == 'Completed':
                create_notification(
                    student_arid_no=student_arid,
                    notification_type='Meeting_Completed',
                    title='✅ Meeting Completed',
                    message=f'Your meeting with {advisor_name} on {formatted_date} has been marked as completed. '
                           f'Check your feedback section for any notes from your advisor.',
                    related_id=appointment_id
                )
        
        return jsonify({
            'success': True,
            'message': 'Appointment updated successfully'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Update Appointment Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/appointments/<int:appointment_id>/feedback', methods=['POST'])
def add_appointment_feedback(appointment_id):
    """Add feedback after completing an appointment"""
    try:
        data = request.get_json()
        feedback = data.get('feedback')
        recommendations = data.get('recommendations')
        follow_up_needed = data.get('follow_up_needed', False)
        
        appt_details = db.session.execute(
            text("""
                SELECT a.Student_Arid_No, a.Appointment_Date, adv.Full_Name
                FROM Advisor_Appointments a
                JOIN Advisors adv ON a.Advisor_ID = adv.Advisor_ID
                WHERE a.Appointment_ID = :id
            """),
            {'id': appointment_id}
        ).fetchone()
        
        db.session.execute(
            text("""
                UPDATE Advisor_Appointments 
                SET Status = 'Completed',
                    Notes = ISNULL(Notes, '') + CHAR(13) + CHAR(10) + '--- Feedback ---' + CHAR(13) + CHAR(10) + :feedback
                WHERE Appointment_ID = :appointment_id
            """),
            {
                'appointment_id': appointment_id,
                'feedback': feedback
            }
        )
        
        if follow_up_needed:
            appt_info = db.session.execute(
                text("SELECT Student_Arid_No, Advisor_ID FROM Advisor_Appointments WHERE Appointment_ID = :id"),
                {'id': appointment_id}
            ).fetchone()
            
            if appt_info:
                db.session.execute(
                    text("""
                        INSERT INTO Advisor_Referrals 
                        (Student_Arid_No, Advisor_ID, Issue_Category, Referral_Reason, 
                         Referral_Date, Status, Advisor_Notes, Created_By)
                        VALUES 
                        (:student_arid, :advisor_id, 'Follow-up Required', :reason,
                         GETDATE(), 'Active', :notes, 'System')
                    """),
                    {
                        'student_arid': appt_info[0],
                        'advisor_id': appt_info[1],
                        'reason': f"Follow-up required after appointment {appointment_id}",
                        'notes': recommendations or 'Schedule follow-up session'
                    }
                )
                
                create_notification(
                    student_arid_no=appt_info[0],
                    notification_type='Referral_Created',
                    title='📝 Follow-up Referral Created',
                    message=f'A follow-up referral has been created for you based on your recent meeting. '
                           f'Your advisor will contact you to schedule the next session.',
                    related_id=appointment_id
                )
        
        db.session.commit()
        
        if appt_details:
            formatted_date = appt_details[1].strftime('%A, %B %d') if appt_details[1] else 'recent meeting'
            create_notification(
                student_arid_no=appt_details[0],
                notification_type='Feedback_Available',
                title='💬 Meeting Feedback Available',
                message=f'Your advisor {appt_details[2]} has added feedback from your meeting on {formatted_date}. '
                       f'Check your meetings section to view the details.',
                related_id=appointment_id
            )
        
        return jsonify({
            'success': True,
            'message': 'Feedback added successfully' + (' Follow-up referral created.' if follow_up_needed else '')
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Appointment Feedback Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# REFERRAL MANAGEMENT
# ============================================================================

@advisor_meetings_bp.route('/advisor/referrals/<int:advisor_id>', methods=['GET'])
def get_advisor_referrals(advisor_id):
    """Get all referrals for an advisor"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    r.Referral_ID,
                    r.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Department,
                    r.Issue_Category,
                    r.Referral_Reason,
                    r.Referral_Date,
                    r.Status,
                    r.Advisor_Notes,
                    r.Session_Date,
                    r.Created_By,
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent
                FROM Advisor_Referrals r
                JOIN Students s ON r.Student_Arid_No = s.Student_Arid_No
                LEFT JOIN (
                    SELECT Student_Arid_No, Severity_Label, 
                           Final_Stress_Percent, Final_Anxiety_Percent, 
                           Final_Depression_Percent,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON r.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE r.Advisor_ID = :advisor_id
                ORDER BY 
                    CASE r.Status 
                        WHEN 'Active' THEN 0 
                        WHEN 'Pending' THEN 1 
                        WHEN 'Resolved' THEN 2 
                        ELSE 3 
                    END,
                    r.Referral_Date DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        referrals = []
        for row in result.fetchall():
            referrals.append({
                'referral_id': row[0],
                'student_arid_no': row[1],
                'student_name': row[2],
                'department': row[3],
                'issue_category': row[4],
                'referral_reason': row[5],
                'referral_date': row[6].isoformat() if row[6] else None,
                'status': row[7],
                'advisor_notes': row[8],
                'session_date': row[9].isoformat() if row[9] else None,
                'created_by': row[10],
                'mental_health_context': {
                    'severity': row[11],
                    'stress_percent': float(row[12]) if row[12] else 0,
                    'anxiety_percent': float(row[13]) if row[13] else 0,
                    'depression_percent': float(row[14]) if row[14] else 0
                }
            })
        
        return jsonify({
            'success': True,
            'referrals': referrals,
            'active_count': sum(1 for r in referrals if r['status'] == 'Active'),
            'pending_count': sum(1 for r in referrals if r['status'] == 'Pending')
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Referrals Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/referrals/create', methods=['POST'])
def create_referral():
    """Create a new referral for a student"""
    try:
        data = request.get_json()
        
        student_arid_no = data.get('student_arid_no')
        advisor_id = data.get('advisor_id')
        issue_category = data.get('issue_category', 'General')
        referral_reason = data.get('referral_reason')
        advisor_notes = data.get('advisor_notes', '')
        
        if not all([student_arid_no, advisor_id, referral_reason]):
            return jsonify({
                'success': False,
                'message': 'Student ARID, Advisor ID, and Referral Reason are required'
            }), 400
        
        existing = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Advisor_Referrals
                WHERE Student_Arid_No = :student_arid 
                AND Advisor_ID = :advisor_id
                AND Status IN ('Active', 'Pending')
            """),
            {'student_arid': student_arid_no, 'advisor_id': advisor_id}
        ).scalar()
        
        if existing > 0:
            return jsonify({
                'success': False,
                'message': 'Active referral already exists for this student'
            }), 409
        
        advisor_result = db.session.execute(
            text("SELECT Full_Name FROM Advisors WHERE Advisor_ID = :id"),
            {'id': advisor_id}
        ).fetchone()
        advisor_name = advisor_result[0] if advisor_result else 'Your Advisor'
        
        result = db.session.execute(
            text("""
                INSERT INTO Advisor_Referrals 
                (Student_Arid_No, Advisor_ID, Issue_Category, Referral_Reason,
                 Referral_Date, Status, Advisor_Notes, Created_By)
                OUTPUT INSERTED.Referral_ID
                VALUES 
                (:student_arid, :advisor_id, :category, :reason,
                 GETDATE(), 'Active', :notes, 'Advisor')
            """),
            {
                'student_arid': student_arid_no,
                'advisor_id': advisor_id,
                'category': issue_category,
                'reason': referral_reason,
                'notes': advisor_notes
            }
        )
        
        referral_id = result.scalar()
        db.session.commit()
        
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='Referral_Created',
            title='🆕 Support Referral Created',
            message=f'{advisor_name} has created a support referral for you regarding: {issue_category}. '
                   f'Reason: {referral_reason}. Your advisor will work with you on this matter.',
            related_id=referral_id
        )
        
        return jsonify({
            'success': True,
            'message': 'Referral created successfully',
            'referral_id': referral_id
        }), 201
        
    except Exception as e:
        import traceback
        print(f"[Create Referral Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/referrals/<int:referral_id>/update', methods=['POST'])
def update_referral(referral_id):
    """Update referral status or notes"""
    try:
        data = request.get_json()
        status = data.get('status')
        advisor_notes = data.get('advisor_notes')
        session_date = data.get('session_date')
        
        current = db.session.execute(
            text("""
                SELECT r.Student_Arid_No, r.Status, r.Issue_Category, adv.Full_Name
                FROM Advisor_Referrals r
                JOIN Advisors adv ON r.Advisor_ID = adv.Advisor_ID
                WHERE r.Referral_ID = :id
            """),
            {'id': referral_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        student_arid = current[0]
        old_status = current[1]
        issue_category = current[2]
        advisor_name = current[3]
        
        update_fields = []
        params = {'referral_id': referral_id}
        
        if status:
            update_fields.append("Status = :status")
            params['status'] = status
        
        if advisor_notes is not None:
            update_fields.append("Advisor_Notes = :notes")
            params['notes'] = advisor_notes
        
        if session_date:
            update_fields.append("Session_Date = :session_date")
            params['session_date'] = session_date
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"UPDATE Advisor_Referrals SET {', '.join(update_fields)} WHERE Referral_ID = :referral_id"
        
        db.session.execute(text(query), params)
        db.session.commit()
        
        if status and status != old_status and status == 'Resolved':
            create_notification(
                student_arid_no=student_arid,
                notification_type='Referral_Resolved',
                title='✅ Support Referral Resolved',
                message=f'Your support referral regarding "{issue_category}" has been marked as resolved by {advisor_name}. '
                       f'If you need further assistance, please contact your advisor.',
                related_id=referral_id
            )
        
        return jsonify({
            'success': True,
            'message': 'Referral updated successfully'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Update Referral Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/advisor/referrals/<int:referral_id>/feedback', methods=['POST'])
def add_referral_feedback(referral_id):
    """Add detailed feedback/support notes to a referral"""
    try:
        data = request.get_json()
        support_notes = data.get('support_notes')
        action_taken = data.get('action_taken')
        student_progress = data.get('student_progress')
        
        info = db.session.execute(
            text("""
                SELECT r.Student_Arid_No, r.Issue_Category, adv.Full_Name
                FROM Advisor_Referrals r
                JOIN Advisors adv ON r.Advisor_ID = adv.Advisor_ID
                WHERE r.Referral_ID = :id
            """),
            {'id': referral_id}
        ).fetchone()
        
        feedback_text = f"""
Support Session Feedback:
-------------------------
Action Taken: {action_taken}
Student Progress: {student_progress}
Support Notes: {support_notes}
Recorded: {datetime.now().strftime('%Y-%m-%d %H:%M')}
"""
        
        db.session.execute(
            text("""
                UPDATE Advisor_Referrals 
                SET Advisor_Notes = ISNULL(Advisor_Notes, '') + CHAR(13) + CHAR(10) + :feedback,
                    Status = CASE 
                        WHEN :progress = 'Improving' THEN 'Resolved'
                        WHEN :progress = 'Declining' THEN 'Active'
                        ELSE Status 
                    END
                WHERE Referral_ID = :referral_id
            """),
            {
                'referral_id': referral_id,
                'feedback': feedback_text,
                'progress': student_progress
            }
        )
        db.session.commit()
        
        if info:
            progress_emoji = '📈' if student_progress == 'Improving' else '📊' if student_progress == 'Stable' else '⚠️'
            create_notification(
                student_arid_no=info[0],
                notification_type='Referral_Feedback',
                title=f'{progress_emoji} Referral Update: {student_progress}',
                message=f'Your advisor {info[2]} has provided an update on your support referral for "{info[1]}". '
                       f'Progress status: {student_progress}. Check your referrals for details.',
                related_id=referral_id
            )
        
        return jsonify({
            'success': True,
            'message': 'Support feedback recorded successfully'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Referral Feedback Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# STUDENT-SIDE APPOINTMENT ENDPOINTS
# ============================================================================

@advisor_meetings_bp.route('/student/appointments/<arid_no>', methods=['GET'])
def get_student_appointments(arid_no):
    """Get all appointments for a student"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    a.Appointment_ID,
                    a.Appointment_Date,
                    a.Duration_Minutes,
                    a.Status,
                    a.Notes,
                    a.Student_Concerns,
                    adv.Full_Name as Advisor_Name,
                    adv.Department as Advisor_Dept,
                    adv.Office_Location
                FROM Advisor_Appointments a
                JOIN Advisors adv ON a.Advisor_ID = adv.Advisor_ID
                WHERE a.Student_Arid_No = :arid_no
                ORDER BY a.Appointment_Date DESC
            """),
            {'arid_no': arid_no}
        )
        
        appointments = []
        for row in result.fetchall():
            appointments.append({
                'appointment_id': row[0],
                'appointment_date': row[1].isoformat() if row[1] else None,
                'duration_minutes': row[2],
                'status': row[3],
                'notes': row[4],
                'student_concerns': row[5],
                'advisor_name': row[6],
                'advisor_department': row[7],
                'office_location': row[8]
            })
        
        return jsonify({
            'success': True,
            'appointments': appointments
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Student Appointments Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@advisor_meetings_bp.route('/student/request-appointment', methods=['POST'])
def student_request_appointment():
    """Student requests an appointment with their assigned advisor"""
    try:
        data = request.get_json()
        student_arid_no = data.get('student_arid_no')
        preferred_date = data.get('preferred_date')
        concerns = data.get('concerns', '')
        
        advisor_result = db.session.execute(
            text("SELECT Advisor_ID FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': student_arid_no}
        ).fetchone()
        
        if not advisor_result or not advisor_result[0]:
            return jsonify({
                'success': False,
                'message': 'No advisor assigned to this student'
            }), 400
        
        advisor_id = advisor_result[0]
        
        advisor_name_result = db.session.execute(
            text("SELECT Full_Name FROM Advisors WHERE Advisor_ID = :id"),
            {'id': advisor_id}
        ).fetchone()
        advisor_name = advisor_name_result[0] if advisor_name_result else 'Your Advisor'
        
        result = db.session.execute(
            text("""
                INSERT INTO Advisor_Appointments 
                (Student_Arid_No, Advisor_ID, Appointment_Date, Duration_Minutes,
                 Status, Student_Concerns, Created_At)
                OUTPUT INSERTED.Appointment_ID
                VALUES 
                (:student_arid, :advisor_id, :preferred_date, 30,
                 'Pending', :concerns, GETDATE())
            """),
            {
                'student_arid': student_arid_no,
                'advisor_id': advisor_id,
                'preferred_date': preferred_date,
                'concerns': concerns
            }
        )
        
        appointment_id = result.scalar()
        db.session.commit()
        
        try:
            pref_datetime = datetime.fromisoformat(preferred_date.replace('Z', '+00:00'))
            formatted_pref = pref_datetime.strftime('%A, %B %d at %I:%M %p')
        except:
            formatted_pref = preferred_date
        
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='Appointment_Request_Submitted',
            title='📨 Appointment Request Sent',
            message=f'Your appointment request for {formatted_pref} with {advisor_name} has been submitted. '
                   f'You will be notified once it is confirmed.',
            related_id=appointment_id
        )
        
        return jsonify({
            'success': True,
            'message': 'Appointment request submitted. Awaiting advisor confirmation.',
            'appointment_id': appointment_id
        }), 201
        
    except Exception as e:
        import traceback
        print(f"[Request Appointment Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# AVAILABILITY & SCHEDULING HELPERS
# ============================================================================

@advisor_meetings_bp.route('/advisor/availability/<int:advisor_id>', methods=['GET'])
def get_advisor_availability(advisor_id):
    """Get advisor's available time slots"""
    try:
        advisor_result = db.session.execute(
            text("SELECT Available_Hours FROM Advisors WHERE Advisor_ID = :id"),
            {'id': advisor_id}
        ).fetchone()
        
        available_hours = advisor_result[0] if advisor_result else 'Mon-Fri 9AM-5PM'
        
        start_date = datetime.now()
        end_date = start_date + timedelta(days=7)
        
        appointments_result = db.session.execute(
            text("""
                SELECT Appointment_Date, Duration_Minutes
                FROM Advisor_Appointments
                WHERE Advisor_ID = :advisor_id
                AND Appointment_Date BETWEEN :start AND :end
                AND Status IN ('Scheduled', 'Pending')
            """),
            {
                'advisor_id': advisor_id,
                'start': start_date,
                'end': end_date
            }
        )
        
        booked_slots = []
        for row in appointments_result.fetchall():
            start = row[0]
            end = start + timedelta(minutes=row[1])
            booked_slots.append((start, end))
        
        available_slots = []
        current = start_date
        while current < end_date:
            if current.weekday() < 5:
                for hour in range(9, 17):
                    slot_start = current.replace(hour=hour, minute=0, second=0)
                    slot_end = slot_start + timedelta(minutes=30)
                    
                    is_available = True
                    for booked_start, booked_end in booked_slots:
                        if slot_start < booked_end and slot_end > booked_start:
                            is_available = False
                            break
                    
                    if is_available and slot_start > datetime.now():
                        available_slots.append({
                            'date': slot_start.isoformat(),
                            'time': slot_start.strftime('%I:%M %p'),
                            'day': slot_start.strftime('%A, %B %d')
                        })
            
            current += timedelta(days=1)
        
        return jsonify({
            'success': True,
            'available_hours_pattern': available_hours,
            'available_slots': available_slots[:20],
            'booked_count': len(booked_slots)
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Availability Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500