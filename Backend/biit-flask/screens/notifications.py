from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
from datetime import datetime

notifications_bp = Blueprint('notifications', __name__)

def create_notification(student_arid_no, notification_type, title, message, related_id=None):
    """Helper function to create a notification in Student_Notifications table"""
    try:
        db.session.execute(
            text("""
                INSERT INTO Student_Notifications 
                (Student_Arid_No, Notification_Type, Title, Message, Related_ID, Created_At)
                VALUES (:student_arid, :type, :title, :message, :related_id, GETDATE())
            """),
            {
                'student_arid': student_arid_no,
                'type': notification_type,
                'title': title,
                'message': message,
                'related_id': related_id
            }
        )
        db.session.commit()
        return True
    except Exception as e:
        print(f"[Create Notification Error] {e}")
        return False


def log_referral_history(external_ref_id, status_from, status_to, changed_by, notes=''):
    """Helper function to log referral status changes to External_Referral_History"""
    try:
        db.session.execute(
            text("""
                INSERT INTO External_Referral_History 
                (External_Ref_ID, Status_From, Status_To, Changed_By, Changed_At, Notes)
                VALUES (:ref_id, :from_status, :to_status, :changed_by, GETDATE(), :notes)
            """),
            {
                'ref_id': external_ref_id,
                'from_status': status_from,
                'to_status': status_to,
                'changed_by': changed_by,
                'notes': notes
            }
        )
        db.session.commit()
        return True
    except Exception as e:
        print(f"[History Log Error] {e}")
        return False


# ============================================================================
# STUDENT APPOINTMENT ACTIONS
# ============================================================================

@notifications_bp.route('/notifications/appointments/<int:external_ref_id>/confirm', methods=['POST'])
def confirm_appointment(external_ref_id):
    """
    Student confirms a proposed appointment from External_Referrals
    Updates BOTH Status and Appointment_Status fields
    """
    try:
        data = request.get_json()
        student_arid_no = data.get('student_arid_no')
        
        if not student_arid_no:
            return jsonify({
                'success': False,
                'message': 'student_arid_no is required'
            }), 400
        
        # Get current referral details - FIXED: Use correct column names
        referral = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID, er.Student_Arid_No, er.Professional_ID,
                    er.Appointment_Status, er.Professional_Proposed_Date, er.Status,
                    mhp.Full_Name as Professional_Name, mhp.Specialization,
                    er.Preferred_Date_Start, er.Preferred_Date_End
                FROM External_Referrals er
                LEFT JOIN Mental_Health_Professionals mhp ON er.Professional_ID = mhp.Professional_ID
                WHERE er.External_Ref_ID = :ref_id 
                AND er.Student_Arid_No = :student_arid
            """),
            {'ref_id': external_ref_id, 'student_arid': student_arid_no}
        ).fetchone()
        
        if not referral:
            return jsonify({
                'success': False, 
                'message': 'Referral not found or unauthorized'
            }), 404
        
        # Extract current values
        current_appt_status = referral[3]
        current_status = referral[5]
        professional_name = referral[6] or 'your assigned professional'
        proposed_datetime = referral[4]
        
        # Validate current status
        if current_appt_status == 'Confirmed':
            return jsonify({
                'success': False, 
                'message': 'Appointment is already confirmed'
            }), 400
        if current_appt_status == 'Cancelled':
            return jsonify({
                'success': False, 
                'message': 'Appointment has been cancelled'
            }), 400
        if current_appt_status == 'Completed':
            return jsonify({
                'success': False, 
                'message': 'Appointment is already completed'
            }), 400
        
        if not proposed_datetime:
            return jsonify({
                'success': False, 
                'message': 'No proposed date/time available to confirm'
            }), 400
        
        # FIXED: Update BOTH Status and Appointment_Status
        db.session.execute(
            text("""
                UPDATE External_Referrals
                SET Appointment_Status = 'Confirmed',
                    Status = 'Confirmed',
                    Confirmed_At = GETDATE(),
                    Confirmed_By = 'Student',
                    Student_Confirmed_At = GETDATE(),
                    Final_Session_Date = :proposed_datetime,
                    Updated_At = GETDATE(),
                    Is_Notified_Student = 1
                WHERE External_Ref_ID = :ref_id
            """),
            {
                'ref_id': external_ref_id,
                'proposed_datetime': proposed_datetime
            }
        )
        
        # Log to history
        log_referral_history(
            external_ref_id=external_ref_id,
            status_from=current_appt_status or 'Proposed',
            status_to='Confirmed',
            changed_by='Student',
            notes=f'Student confirmed appointment for {proposed_datetime}'
        )
        
        # Create confirmation notification for student
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='Appointment_Confirmed',
            title='Appointment Confirmed',
            message=f'Your appointment with {professional_name} on {proposed_datetime.strftime("%A, %B %d at %I:%M %p") if isinstance(proposed_datetime, datetime) else proposed_datetime} has been confirmed. Please arrive 10 minutes early.',
            related_id=external_ref_id
        )
        
        # Create notification for professional (if Professional_Notifications table exists)
        try:
            professional_id = referral[2]
            if professional_id:
                db.session.execute(
                    text("""
                        INSERT INTO Professional_Notifications 
                        (Professional_ID, Notification_Type, Title, Message, Related_ID, Created_At)
                        VALUES (:prof_id, 'Appointment_Confirmed', 'Student Confirmed Appointment', 
                                :message, :ref_id, GETDATE())
                    """),
                    {
                        'prof_id': professional_id,
                        'message': f'Student {student_arid_no} has confirmed the appointment scheduled for {proposed_datetime}',
                        'ref_id': external_ref_id
                    }
                )
                # Update professional notified flag
                db.session.execute(
                    text("""
                        UPDATE External_Referrals 
                        SET Is_Notified_Professional = 1 
                        WHERE External_Ref_ID = :ref_id
                    """),
                    {'ref_id': external_ref_id}
                )
        except Exception as e:
            # Professional_Notifications table might not exist, log but don't fail
            print(f"[Professional Notification Warning] {e}")
        
        # Mark original notification as read (Therapy_Session_Available or External_Support_Referral)
        db.session.execute(
            text("""
                UPDATE Student_Notifications 
                SET Is_Read = 1, Read_At = GETDATE()
                WHERE Related_ID = :ref_id 
                AND Student_Arid_No = :student_arid
                AND Notification_Type IN ('Therapy_Session_Available', 'External_Support_Referral', 'Appointment_Proposed')
            """),
            {
                'ref_id': external_ref_id,
                'student_arid': student_arid_no
            }
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Appointment confirmed successfully',
            'external_ref_id': external_ref_id,
            'appointment_status': 'Confirmed',
            'status': 'Confirmed',
            'professional_name': professional_name,
            'confirmed_at': datetime.now().isoformat(),
            'session_date': proposed_datetime.isoformat() if isinstance(proposed_datetime, datetime) else str(proposed_datetime)
        }), 200
        
    except Exception as e:
        db.session.rollback()
        print(f"[Confirm Appointment Error] {e}")
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/notifications/appointments/<int:external_ref_id>/reschedule', methods=['POST'])
def request_reschedule(external_ref_id):
    """
    Student requests to reschedule an appointment
    """
    try:
        data = request.get_json()
        student_arid_no = data.get('student_arid_no')
        preferred_date = data.get('preferred_date')  # Format: YYYY-MM-DD
        preferred_time = data.get('preferred_time')  # Format: HH:MM
        reason = data.get('reason', '')
        
        # Validate required fields
        if not preferred_date or not preferred_time:
            return jsonify({
                'success': False,
                'message': 'preferred_date and preferred_time are required'
            }), 400
        
        # Get current referral details
        referral = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID, er.Student_Arid_No, er.Professional_ID,
                    er.Appointment_Status, er.Professional_Proposed_Date, er.Status,
                    mhp.Full_Name as Professional_Name
                FROM External_Referrals er
                LEFT JOIN Mental_Health_Professionals mhp ON er.Professional_ID = mhp.Professional_ID
                WHERE er.External_Ref_ID = :ref_id 
                AND er.Student_Arid_No = :student_arid
            """),
            {'ref_id': external_ref_id, 'student_arid': student_arid_no}
        ).fetchone()
        
        if not referral:
            return jsonify({
                'success': False, 
                'message': 'Referral not found or unauthorized'
            }), 404
        
        current_appt_status = referral[3]
        professional_name = referral[6] or 'your assigned professional'
        professional_id = referral[2]
        
        # Validate current status
        if current_appt_status in ['Completed', 'Cancelled']:
            return jsonify({
                'success': False, 
                'message': f'Cannot reschedule appointment with status: {current_appt_status}'
            }), 400
        
        # FIXED: Update Appointment_Status to 'Reschedule_Requested'
        db.session.execute(
            text("""
                UPDATE External_Referrals
                SET Student_Preferred_Date = :preferred_date,
                    Student_Preferred_Time = :preferred_time,
                    Reschedule_Reason = :reason,
                    Reschedule_Requested_At = GETDATE(),
                    Appointment_Status = 'Reschedule_Requested',
                    Status = 'Reschedule_Requested',
                    Updated_At = GETDATE(),
                    Is_Notified_Professional = 0
                WHERE External_Ref_ID = :ref_id
            """),
            {
                'ref_id': external_ref_id,
                'preferred_date': preferred_date,
                'preferred_time': preferred_time,
                'reason': reason
            }
        )
        
        # Log to history
        log_referral_history(
            external_ref_id=external_ref_id,
            status_from=current_appt_status or 'Proposed',
            status_to='Reschedule_Requested',
            changed_by='Student',
            notes=f'Student requested reschedule. Preferred: {preferred_date} {preferred_time}. Reason: {reason}'
        )
        
        # Create notification for student
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='Reschedule_Requested',
            title='Reschedule Request Sent',
            message=f'Your request to reschedule with {professional_name} has been sent. Preferred: {preferred_date} at {preferred_time}. You will be notified once confirmed.',
            related_id=external_ref_id
        )
        
        # Notify professional
        try:
            if professional_id:
                db.session.execute(
                    text("""
                        INSERT INTO Professional_Notifications 
                        (Professional_ID, Notification_Type, Title, Message, Related_ID, Created_At)
                        VALUES (:prof_id, 'Reschedule_Requested', 'Student Requested Reschedule', 
                                :message, :ref_id, GETDATE())
                    """),
                    {
                        'prof_id': professional_id,
                        'message': f'Student {student_arid_no} requested to reschedule. Preferred: {preferred_date} {preferred_time}. Reason: {reason}',
                        'ref_id': external_ref_id
                    }
                )
        except Exception as e:
            print(f"[Professional Notification Warning] {e}")
        
        # Mark original notification as read
        db.session.execute(
            text("""
                UPDATE Student_Notifications 
                SET Is_Read = 1, Read_At = GETDATE()
                WHERE Related_ID = :ref_id 
                AND Student_Arid_No = :student_arid
                AND Notification_Type IN ('Therapy_Session_Available', 'External_Support_Referral', 'Appointment_Proposed')
            """),
            {
                'ref_id': external_ref_id,
                'student_arid': student_arid_no
            }
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Reschedule request sent successfully',
            'external_ref_id': external_ref_id,
            'appointment_status': 'Reschedule_Requested',
            'status': 'Reschedule_Requested',
            'preferred_date': preferred_date,
            'preferred_time': preferred_time
        }), 200
        
    except Exception as e:
        db.session.rollback()
        print(f"[Reschedule Request Error] {e}")
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/notifications/appointments/<int:external_ref_id>/cancel', methods=['POST'])
def cancel_appointment(external_ref_id):
    """
    Student cancels an appointment
    """
    try:
        data = request.get_json()
        student_arid_no = data.get('student_arid_no')
        cancel_reason = data.get('reason', '')
        
        # Get current referral details
        referral = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID, er.Student_Arid_No, er.Professional_ID,
                    er.Appointment_Status, er.Professional_Proposed_Date, er.Status,
                    mhp.Full_Name as Professional_Name
                FROM External_Referrals er
                LEFT JOIN Mental_Health_Professionals mhp ON er.Professional_ID = mhp.Professional_ID
                WHERE er.External_Ref_ID = :ref_id 
                AND er.Student_Arid_No = :student_arid
            """),
            {'ref_id': external_ref_id, 'student_arid': student_arid_no}
        ).fetchone()
        
        if not referral:
            return jsonify({
                'success': False, 
                'message': 'Referral not found or unauthorized'
            }), 404
        
        current_appt_status = referral[3]
        professional_name = referral[6] or 'your assigned professional'
        professional_id = referral[2]
        proposed_datetime = referral[4]
        
        # Validate current status
        if current_appt_status == 'Completed':
            return jsonify({
                'success': False, 
                'message': 'Cannot cancel completed appointment'
            }), 400
        if current_appt_status == 'Cancelled':
            return jsonify({
                'success': False, 
                'message': 'Appointment is already cancelled'
            }), 400
        
        # FIXED: Update Appointment_Status to 'Cancelled'
        db.session.execute(
            text("""
                UPDATE External_Referrals
                SET Appointment_Status = 'Cancelled',
                    Status = 'Cancelled',
                    Cancelled_By = 'Student',
                    Cancellation_Reason = :reason,
                    Cancelled_At = GETDATE(),
                    Updated_At = GETDATE(),
                    Is_Notified_Professional = 0
                WHERE External_Ref_ID = :ref_id
            """),
            {
                'ref_id': external_ref_id,
                'reason': cancel_reason
            }
        )
        
        # Log to history
        log_referral_history(
            external_ref_id=external_ref_id,
            status_from=current_appt_status or 'Proposed',
            status_to='Cancelled',
            changed_by='Student',
            notes=f'Student cancelled appointment. Reason: {cancel_reason}'
        )
        
        # Create notification for student
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='Appointment_Cancelled',
            title='Appointment Cancelled',
            message=f'Your appointment with {professional_name} on {proposed_datetime.strftime("%A, %B %d at %I:%M %p") if isinstance(proposed_datetime, datetime) else "the scheduled date"} has been cancelled.',
            related_id=external_ref_id
        )
        
        # Notify professional
        try:
            if professional_id:
                db.session.execute(
                    text("""
                        INSERT INTO Professional_Notifications 
                        (Professional_ID, Notification_Type, Title, Message, Related_ID, Created_At)
                        VALUES (:prof_id, 'Appointment_Cancelled', 'Student Cancelled Appointment', 
                                :message, :ref_id, GETDATE())
                    """),
                    {
                        'prof_id': professional_id,
                        'message': f'Student {student_arid_no} cancelled appointment scheduled for {proposed_datetime}. Reason: {cancel_reason}',
                        'ref_id': external_ref_id
                    }
                )
        except Exception as e:
            print(f"[Professional Notification Warning] {e}")
        
        # Mark all related notifications as read
        db.session.execute(
            text("""
                UPDATE Student_Notifications 
                SET Is_Read = 1, Read_At = GETDATE()
                WHERE Related_ID = :ref_id 
                AND Student_Arid_No = :student_arid
            """),
            {
                'ref_id': external_ref_id,
                'student_arid': student_arid_no
            }
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Appointment cancelled successfully',
            'external_ref_id': external_ref_id,
            'appointment_status': 'Cancelled',
            'status': 'Cancelled',
            'cancelled_at': datetime.now().isoformat()
        }), 200
        
    except Exception as e:
        db.session.rollback()
        print(f"[Cancel Appointment Error] {e}")
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/notifications/appointments/<int:external_ref_id>/details', methods=['GET'])
def get_appointment_details(external_ref_id):
    """
    Get detailed appointment info from External_Referrals for student notification action screen
    """
    try:
        student_arid_no = request.args.get('student_arid_no')
        
        if not student_arid_no:
            return jsonify({
                'success': False,
                'message': 'student_arid_no query parameter is required'
            }), 400
        
        # Get comprehensive referral details - FIXED: Use correct column names
        result = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID,
                    er.Student_Arid_No,
                    er.Professional_ID,
                    mhp.Full_Name as professional_name,
                    mhp.Specialization as specialization,
                    mhp.Email as professional_email,
                    mhp.Contact_Number as professional_phone,
                    mhp.Clinic_Address as office_location,
                    er.Issue_Category,
                    er.Referral_Reason,
                    er.Urgency_Level,
                    er.Status as referral_status,
                    er.Appointment_Status,
                    er.Professional_Proposed_Date as proposed_datetime,
                    er.Preferred_Date_Start,
                    er.Preferred_Date_End,
                    er.Final_Session_Date,
                    er.Advisor_Notes,
                    er.Professional_Notes,
                    er.Student_Concerns,
                    er.Student_Preferred_Date,
                    er.Student_Preferred_Time,
                    er.Reschedule_Reason,
                    er.Reschedule_Requested_At,
                    er.Cancelled_By,
                    er.Cancellation_Reason,
                    er.Created_At,
                    er.Student_Confirmed_At,
                    er.Completed_At
                FROM External_Referrals er
                LEFT JOIN Mental_Health_Professionals mhp ON er.Professional_ID = mhp.Professional_ID
                WHERE er.External_Ref_ID = :ref_id 
                AND er.Student_Arid_No = :student_arid
            """),
            {'ref_id': external_ref_id, 'student_arid': student_arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({
                'success': False,
                'message': 'Referral not found or unauthorized'
            }), 404
        
        # Determine available actions based on current status
        appt_status = result[12]
        
        actions_available = {
            'can_confirm': appt_status == 'Proposed',
            'can_reschedule': appt_status in ['Proposed', 'Confirmed'],
            'can_cancel': appt_status in ['Proposed', 'Confirmed', 'Reschedule_Requested'],
            'can_view_notes': appt_status in ['Confirmed', 'Completed']
        }
        
        return jsonify({
            'success': True,
            'appointment': {
                'external_ref_id': result[0],
                'student_arid_no': result[1],
                'professional_id': result[2],
                'professional': {
                    'name': result[3],
                    'specialization': result[4],
                    'email': result[5],
                    'phone': result[6],
                    'office_location': result[7]
                },
                'referral_details': {
                    'issue_category': result[8],
                    'referral_reason': result[9],
                    'urgency_level': result[10],
                    'status': result[11]
                },
                'appointment': {
                    'status': appt_status,
                    'proposed_datetime': result[13].isoformat() if result[13] else None,
                    'student_preferred_start': result[14].isoformat() if result[14] else None,
                    'student_preferred_end': result[15].isoformat() if result[15] else None,
                    'final_session_date': result[16].isoformat() if result[16] else None,
                    'student_confirmed_at': result[25].isoformat() if result[25] else None,
                    'completed_at': result[26].isoformat() if result[26] else None
                },
                'notes': {
                    'advisor_notes': result[17],
                    'professional_notes': result[18],
                    'student_concerns': result[19]
                },
                'reschedule_info': {
                    'student_preferred_date': result[20].isoformat() if result[20] else None,
                    'student_preferred_time': str(result[21]) if result[21] else None,
                    'reason': result[22],
                    'requested_at': result[23].isoformat() if result[23] else None
                } if result[22] else None,
                'cancellation_info': {
                    'cancelled_by': result[24],
                    'reason': result[25]
                } if appt_status == 'Cancelled' else None,
                'created_at': result[27].isoformat() if result[27] else None,
                'actions_available': actions_available
            }
        }), 200
        
    except Exception as e:
        print(f"[Get Appointment Details Error] {e}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# NOTIFICATION MANAGEMENT
# ============================================================================

@notifications_bp.route('/notifications/<arid_no>', methods=['GET'])
def get_student_notifications(arid_no):
    """Get all notifications for a student from Student_Notifications table"""
    try:
        result = db.session.execute(
            text("""
                SELECT Notification_ID, Notification_Type, Title, Message,
                       Related_ID, Is_Read, Created_At, Read_At
                FROM Student_Notifications
                WHERE Student_Arid_No = :arid_no
                ORDER BY Created_At DESC
            """),
            {'arid_no': arid_no}
        )
        
        notifications = []
        for row in result.fetchall():
            notifications.append({
                'notification_id': row[0],
                'type': row[1],
                'title': row[2],
                'message': row[3],
                'related_id': row[4],
                'is_read': bool(row[5]),
                'created_at': row[6].isoformat() if row[6] else None,
                'read_at': row[7].isoformat() if row[7] else None
            })
        
        unread_count = sum(1 for n in notifications if not n['is_read'])
        
        return jsonify({
            'success': True,
            'notifications': notifications,
            'unread_count': unread_count
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/notifications/<int:notification_id>/read', methods=['POST'])
def mark_notification_read(notification_id):
    """Mark a notification as read"""
    try:
        db.session.execute(
            text("""
                UPDATE Student_Notifications 
                SET Is_Read = 1, Read_At = GETDATE()
                WHERE Notification_ID = :id
            """),
            {'id': notification_id}
        )
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'Marked as read'}), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/notifications/<arid_no>/mark-all-read', methods=['POST'])
def mark_all_notifications_read(arid_no):
    """Mark all notifications as read for a student"""
    try:
        db.session.execute(
            text("""
                UPDATE Student_Notifications 
                SET Is_Read = 1, Read_At = GETDATE()
                WHERE Student_Arid_No = :arid_no AND Is_Read = 0
            """),
            {'arid_no': arid_no}
        )
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'All notifications marked as read'}), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# ALERTS MANAGEMENT
# ============================================================================

@notifications_bp.route('/alerts/<arid_no>', methods=['GET'])
def get_student_alerts(arid_no):
    """
    Get all mental health alerts for a student from Student_Alerts table
    """
    try:
        result = db.session.execute(
            text("""
                SELECT Alert_ID, Alert_Type, Triggered_By_Question_ID,
                       Alert_Time, Is_Acknowledged_By_User, Is_Resolved
                FROM Student_Alerts
                WHERE Student_Arid_No = :arid_no
                ORDER BY Alert_Time DESC
            """),
            {'arid_no': arid_no}
        )
        
        alerts = []
        for row in result.fetchall():
            alerts.append({
                'alert_id': row[0],
                'type': row[1],
                'triggered_by_question_id': row[2],
                'alert_time': row[3].isoformat() if row[3] else None,
                'is_acknowledged': bool(row[4]),
                'is_resolved': bool(row[5])
            })
        
        pending_count = sum(1 for a in alerts if not a['is_acknowledged'])
        
        return jsonify({
            'success': True,
            'alerts': alerts,
            'pending_count': pending_count
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@notifications_bp.route('/alerts/<int:alert_id>/acknowledge', methods=['POST'])
def acknowledge_alert(alert_id):
    """Student acknowledges an alert"""
    try:
        data = request.get_json()
        student_arid_no = data.get('student_arid_no')
        
        # Verify alert belongs to student
        alert = db.session.execute(
            text("""
                SELECT Alert_ID FROM Student_Alerts
                WHERE Alert_ID = :alert_id AND Student_Arid_No = :student_arid
            """),
            {'alert_id': alert_id, 'student_arid': student_arid_no}
        ).fetchone()
        
        if not alert:
            return jsonify({
                'success': False,
                'message': 'Alert not found or unauthorized'
            }), 404
        
        db.session.execute(
            text("""
                UPDATE Student_Alerts 
                SET Is_Acknowledged_By_User = 1
                WHERE Alert_ID = :id
            """),
            {'id': alert_id}
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Alert acknowledged'
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500