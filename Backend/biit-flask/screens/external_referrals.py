from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
from screens.notifications import create_notification
from datetime import datetime, timedelta
import random
import string

# ✅ CORRECT - Add url_prefix here
external_referrals_bp = Blueprint(
    'external_referrals',
    __name__,
    url_prefix='/api'
)

# Now all routes automatically get /api prefix
@external_referrals_bp.route('/professional/request-pin', methods=['POST'])
def request_professional_pin():
    """Generate and send PIN to professional's email for login"""
    try:
        data = request.get_json()
        email = data.get('email')
        
        if not email:
            return jsonify({'success': False, 'message': 'Email is required'}), 400
        
        # Check if professional exists and is active
        result = db.session.execute(
            text("""
                SELECT Professional_ID, Full_Name, Is_Active
                FROM Mental_Health_Professionals
                WHERE Email = :email
            """),
            {'email': email}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'Email not found'}), 404
        
        professional_id = result[0]
        full_name = result[1]
        is_active = result[2]
        
        if not is_active:
            return jsonify({'success': False, 'message': 'Account is inactive'}), 403
        
        # Generate 6-digit PIN
        pin = ''.join(random.choices(string.digits, k=6))
        
        # Store PIN with 30-minute expiry
        expiry = datetime.now() + timedelta(minutes=30)
        db.session.execute(
            text("""
                UPDATE Mental_Health_Professionals
                SET Temp_PIN = :pin, 
                    PIN_Expiry = :expiry
                WHERE Professional_ID = :id
            """),
            {'pin': pin, 'expiry': expiry, 'id': professional_id}
        )
        db.session.commit()
        
        # Print to console for demo
        print(f"\n{'='*50}")
        print(f"PIN for {full_name} ({email}): {pin}")
        print(f"Expires at: {expiry}")
        print(f"{'='*50}\n")
        
        return jsonify({
            'success': True,
            'message': 'PIN sent to your email',
            'demo_pin': pin,
            'expires_in': '30 minutes'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Request PIN Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/professional/login', methods=['POST'])
def professional_login():
    """Verify PIN and login professional"""
    try:
        data = request.get_json()
        email = data.get('email')
        pin = data.get('pin')
        
        if not all([email, pin]):
            return jsonify({'success': False, 'message': 'Email and PIN are required'}), 400
        
        # Verify PIN and check expiry
        result = db.session.execute(
            text("""
                SELECT Professional_ID, Full_Name, Designation, Email, 
                       PIN_Expiry, Is_Active
                FROM Mental_Health_Professionals
                WHERE Email = :email 
                AND Temp_PIN = :pin
            """),
            {'email': email, 'pin': pin}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'Invalid email or PIN'}), 401
        
        professional_id = result[0]
        pin_expiry = result[4]
        is_active = result[5]
        
        if not is_active:
            return jsonify({'success': False, 'message': 'Account is inactive'}), 403
        
        # Check PIN expiry
        if pin_expiry and datetime.now() > pin_expiry:
            return jsonify({
                'success': False, 
                'message': 'PIN expired. Please request a new one.'
            }), 401
        
        # Clear PIN and update last login
        db.session.execute(
            text("""
                UPDATE Mental_Health_Professionals
                SET Temp_PIN = NULL,
                    PIN_Expiry = NULL,
                    Last_Login = GETDATE()
                WHERE Professional_ID = :id
            """),
            {'id': professional_id}
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Login successful',
            'professional': {
                'professional_id': professional_id,
                'full_name': result[1],
                'designation': result[2],
                'email': result[3]
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Professional Login Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@external_referrals_bp.route('/professional/dashboard/<int:professional_id>', methods=['GET'])
def get_professional_dashboard(professional_id):
    """Get dashboard summary for professional"""
    try:
        # Verify professional exists
        prof_check = db.session.execute(
            text("SELECT COUNT(*) FROM Mental_Health_Professionals WHERE Professional_ID = :id"),
            {'id': professional_id}
        ).scalar()
        
        if prof_check == 0:
            return jsonify({'success': False, 'message': 'Professional not found'}), 404
        
        # Get counts - FIXED: Check Appointment_Status field primarily
        pending = db.session.execute(
            text("""
                SELECT COUNT(*) FROM External_Referrals
                WHERE Professional_ID = :id 
                AND (
                    Appointment_Status = 'Pending' 
                    OR Appointment_Status IS NULL
                    OR (Status = 'Advisor_Initiated' AND (Appointment_Status = 'Pending' OR Appointment_Status IS NULL))
                )
            """),
            {'id': professional_id}
        ).scalar()
        
        # FIXED: Check Appointment_Status for awaiting confirmation
        awaiting = db.session.execute(
            text("""
                SELECT COUNT(*) FROM External_Referrals
                WHERE Professional_ID = :id 
                AND Appointment_Status IN ('Proposed', 'Reschedule_Requested')
            """),
            {'id': professional_id}
        ).scalar()
        
        # FIXED: Check Appointment_Status for confirmed
        confirmed = db.session.execute(
            text("""
                SELECT COUNT(*) FROM External_Referrals
                WHERE Professional_ID = :id 
                AND Appointment_Status = 'Confirmed'
                AND Final_Session_Date >= GETDATE()
            """),
            {'id': professional_id}
        ).scalar()
        
        today = db.session.execute(
            text("""
                SELECT COUNT(*) FROM External_Referrals
                WHERE Professional_ID = :id 
                AND Appointment_Status = 'Confirmed'
                AND CAST(Final_Session_Date AS DATE) = CAST(GETDATE() AS DATE)
            """),
            {'id': professional_id}
        ).scalar()
        
        return jsonify({
            'success': True,
            'dashboard': {
                'pending_referrals': pending,
                'awaiting_confirmation': awaiting,
                'confirmed_upcoming': confirmed,
                'today_sessions': today
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Dashboard Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/professionals', methods=['GET'])
def get_professionals():
    """Get all active professionals for advisor selection"""
    try:
        result = db.session.execute(
            text("""
                SELECT Professional_ID, Full_Name, Designation, Specialization,
                       Email, Contact_Number, Clinic_Name, Clinic_Address, Available_Hours
                FROM Mental_Health_Professionals
                WHERE Is_Active = 1
                ORDER BY 
                    CASE Designation 
                        WHEN 'Psychiatrist' THEN 1 
                        WHEN 'Clinical Psychologist' THEN 2 
                        ELSE 3 
                    END,
                    Full_Name
            """)
        )
        
        professionals = []
        for row in result.fetchall():
            professionals.append({
                'professional_id': row[0],
                'full_name': row[1],
                'designation': row[2],
                'specialization': row[3],
                'email': row[4],
                'contact_number': row[5],
                'clinic_name': row[6],
                'clinic_address': row[7],
                'available_hours': row[8]
            })
        
        return jsonify({
            'success': True,
            'professionals': professionals
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/professional/referral-details/<int:external_ref_id>', methods=['GET'])
def get_referral_details_for_professional(external_ref_id):
    """Get full referral details including student mental health history"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID,
                    er.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Gender,
                    s.Department,
                    s.Current_Semester,
                    s.CGPA,
                    s.Email as Student_Email,
                    er.Issue_Category,
                    er.Referral_Reason,
                    er.Urgency_Level,
                    er.Status,
                    er.Appointment_Status,
                    er.Preferred_Date_Start,
                    er.Preferred_Date_End,
                    er.Professional_Proposed_Date,
                    er.Final_Session_Date,
                    er.Advisor_Notes,
                    er.Student_Concerns,
                    er.Created_At,
                    adv.Full_Name as Advisor_Name,
                    adv.Email as Advisor_Email,
                    -- Mental health history
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent,
                    dr.Session_Number,
                    dr.Date_Taken,
                    -- Past sessions count
                    (SELECT COUNT(*) FROM Diagnosis_Results 
                     WHERE Student_Arid_No = er.Student_Arid_No) as Total_Assessments
                FROM External_Referrals er
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                JOIN Advisors adv ON er.Advisor_ID = adv.Advisor_ID
                LEFT JOIN (
                    SELECT Student_Arid_No, Severity_Label, 
                           Final_Stress_Percent, Final_Anxiety_Percent, 
                           Final_Depression_Percent, Session_Number, Date_Taken,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON er.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE er.External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        return jsonify({
            'success': True,
            'referral': {
                'external_ref_id': result[0],
                'student': {
                    'arid_no': result[1],
                    'name': result[2],
                    'gender': result[3],
                    'department': result[4],
                    'semester': result[5],
                    'cgpa': float(result[6]) if result[6] else None,
                    'email': result[7]
                },
                'issue_category': result[8],
                'referral_reason': result[9],
                'urgency_level': result[10],
                'status': result[11],
                'appointment_status': result[12],
                'preferred_date_start': result[13].isoformat() if result[13] else None,
                'preferred_date_end': result[14].isoformat() if result[14] else None,
                'professional_proposed_date': result[15].isoformat() if result[15] else None,
                'final_session_date': result[16].isoformat() if result[16] else None,
                'advisor_notes': result[17],
                'student_concerns': result[18],
                'created_at': result[19].isoformat() if result[19] else None,
                'advisor': {
                    'name': result[20],
                    'email': result[21]
                },
                'mental_health': {
                    'severity': result[22],
                    'stress_percent': float(result[23]) if result[23] else 0,
                    'anxiety_percent': float(result[24]) if result[24] else 0,
                    'depression_percent': float(result[25]) if result[25] else 0,
                    'latest_session': result[26],
                    'assessment_date': result[27].isoformat() if result[27] else None,
                    'total_assessments': result[28]
                }
            }
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/external-referrals/professional/<int:professional_id>', methods=['GET'])
def get_professional_pending_referrals(professional_id):
    """Get all referrals for a professional (pending and history)"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID,
                    er.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Gender,
                    s.Department,
                    s.Current_Semester,
                    er.Issue_Category,
                    er.Referral_Reason,
                    er.Urgency_Level,
                    er.Status,
                    er.Appointment_Status,
                    er.Preferred_Date_Start,
                    er.Preferred_Date_End,
                    er.Professional_Proposed_Date,
                    er.Final_Session_Date,
                    er.Advisor_Notes,
                    er.Student_Concerns,
                    er.Created_At,
                    adv.Full_Name as Advisor_Name,
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent,
                    er.Student_Preferred_Date,
                    er.Student_Preferred_Time,
                    er.Reschedule_Reason
                FROM External_Referrals er
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                JOIN Advisors adv ON er.Advisor_ID = adv.Advisor_ID
                LEFT JOIN (
                    SELECT Student_Arid_No, Severity_Label, 
                           Final_Stress_Percent, Final_Anxiety_Percent, 
                           Final_Depression_Percent,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON er.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE er.Professional_ID = :professional_id
                ORDER BY 
                    CASE er.Appointment_Status
                        WHEN 'Pending' THEN 0
                        WHEN 'Proposed' THEN 1
                        WHEN 'Reschedule_Requested' THEN 2
                        WHEN 'Confirmed' THEN 3
                        WHEN 'Completed' THEN 4
                        WHEN 'Cancelled' THEN 5
                        ELSE 6
                    END,
                    er.Created_At DESC
            """),
            {'professional_id': professional_id}
        )
        
        referrals = []
        for row in result.fetchall():
            referrals.append({
                'external_ref_id': row[0],
                'student_arid_no': row[1],
                'student_name': row[2],
                'gender': row[3],
                'department': row[4],
                'semester': row[5],
                'issue_category': row[6],
                'referral_reason': row[7],
                'urgency_level': row[8],
                'status': row[9],
                'appointment_status': row[10],
                'preferred_date_start': row[11].isoformat() if row[11] else None,
                'preferred_date_end': row[12].isoformat() if row[12] else None,
                'professional_proposed_date': row[13].isoformat() if row[13] else None,
                'final_session_date': row[14].isoformat() if row[14] else None,
                'advisor_notes': row[15],
                'student_concerns': row[16],
                'created_at': row[17].isoformat() if row[17] else None,
                'advisor_name': row[18],
                'mental_health_context': {
                    'severity': row[19],
                    'stress_percent': float(row[20]) if row[20] else 0,
                    'anxiety_percent': float(row[21]) if row[21] else 0,
                    'depression_percent': float(row[22]) if row[22] else 0
                },
                'reschedule_request': {
                    'preferred_date': row[23].isoformat() if row[23] else None,
                    'preferred_time': str(row[24]) if row[24] else None,
                    'reason': row[25]
                } if row[23] else None
            })
        
        return jsonify({
            'success': True,
            'pending_referrals': referrals,
            'total_count': len(referrals)
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Professional Referrals Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# FIXED: Professional propose endpoint - handles all status cases
# ============================================================================
@external_referrals_bp.route('/external-referrals/<int:external_ref_id>/propose', methods=['POST'])
def professional_propose_date(external_ref_id):
    """Professional proposes available date/time for session - FIXED"""
    try:
        data = request.get_json()
        proposed_date = data.get('proposed_date')
        professional_notes = data.get('professional_notes', '')
        duration_minutes = data.get('duration_minutes', 45)
        
        if not proposed_date:
            return jsonify({
                'success': False,
                'message': 'Proposed date is required'
            }), 400
        
        # Get current referral details - check both Status and Appointment_Status
        current = db.session.execute(
            text("""
                SELECT er.Student_Arid_No, er.Advisor_ID, er.Status, er.Appointment_Status, 
                       er.Professional_ID, mp.Full_Name as Professional_Name, 
                       s.First_Name + ' ' + s.Last_Name as Student_Name
                FROM External_Referrals er
                JOIN Mental_Health_Professionals mp ON er.Professional_ID = mp.Professional_ID
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                WHERE er.External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        status = current[2]
        appointment_status = current[3]
        
        # FIXED: Allow proposing if Appointment_Status is Pending, Proposed, Reschedule_Requested, or NULL
        # OR if Status is Advisor_Initiated, Pending_Professional_Confirmation, or Professional_Available
        allowed_appointment_statuses = ['Pending', 'Proposed', 'Reschedule_Requested', None]
        allowed_statuses = ['Advisor_Initiated', 'Pending_Professional_Confirmation', 'Professional_Available', 'Active']
        
        allowed = (
            appointment_status in allowed_appointment_statuses or
            status in allowed_statuses
        )
        
        if not allowed:
            return jsonify({
                'success': False,
                'message': f'Cannot propose date. Current status: {appointment_status or status}'
            }), 400
        
        student_arid = current[0]
        advisor_id = current[1]
        professional_name = current[5]
        student_name = current[6]
        
        # FIXED: Update both Status and Appointment_Status
        db.session.execute(
            text("""
                UPDATE External_Referrals 
                SET Status = 'Professional_Available',
                    Appointment_Status = 'Proposed',
                    Professional_Proposed_Date = :proposed_date,
                    Professional_Notes = :notes,
                    Professional_Responded_At = GETDATE(),
                    Is_Notified_Student = 0
                WHERE External_Ref_ID = :ref_id
            """),
            {
                'ref_id': external_ref_id,
                'proposed_date': proposed_date,
                'notes': professional_notes
            }
        )
        
        # Add to history
        db.session.execute(
            text("""
                INSERT INTO External_Referral_History 
                (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                VALUES (:ref_id, :from_status, 'Proposed', 'Professional', :notes)
            """),
            {'ref_id': external_ref_id, 'from_status': appointment_status or status, 'notes': f'Proposed date: {proposed_date}'}
        )
        
        db.session.commit()
        
        # Format date for notification
        try:
            dt = datetime.fromisoformat(proposed_date.replace('Z', '+00:00'))
            formatted_date = dt.strftime('%A, %B %d at %I:%M %p')
        except:
            formatted_date = proposed_date
        
        # Notify student
        create_notification(
            student_arid_no=student_arid,
            notification_type='External_Session_Available',
            title='📅 Therapy Session Available',
            message=f'{professional_name} is available for a session on {formatted_date}. '
                   f'Please confirm within 24 hours or request a different time.',
            related_id=external_ref_id
        )
        
        return jsonify({
            'success': True,
            'message': 'Date proposed successfully. Student notified.',
            'status': 'Professional_Available',
            'appointment_status': 'Proposed',
            'next_step': 'Student confirmation required'
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Propose Date Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/professional/decline-referral/<int:external_ref_id>', methods=['POST'])
def professional_decline_referral(external_ref_id):
    """Professional declines a referral"""
    try:
        data = request.get_json()
        decline_reason = data.get('decline_reason', 'Schedule conflict')
        
        current = db.session.execute(
            text("""
                SELECT er.Student_Arid_No, er.Advisor_ID, s.First_Name + ' ' + s.Last_Name as Student_Name,
                       adv.Full_Name as Advisor_Name
                FROM External_Referrals er
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                JOIN Advisors adv ON er.Advisor_ID = adv.Advisor_ID
                WHERE er.External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        # Update status to declined
        db.session.execute(
            text("""
                UPDATE External_Referrals
                SET Status = 'Professional_Declined',
                    Appointment_Status = 'Declined',
                    Professional_Notes = :reason,
                    Professional_Responded_At = GETDATE()
                WHERE External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id, 'reason': decline_reason}
        )
        
        # Add to history
        db.session.execute(
            text("""
                INSERT INTO External_Referral_History 
                (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                VALUES (:ref_id, 'Advisor_Initiated', 'Professional_Declined', 'Professional', :reason)
            """),
            {'ref_id': external_ref_id, 'reason': decline_reason}
        )
        
        db.session.commit()
        
        # Notify advisor
        create_notification(
            student_arid_no=current[0],
            notification_type='External_Professional_Declined',
            title='⚠️ Professional Declined Referral',
            message=f'Professional declined referral for {current[2]}. Reason: {decline_reason}. '
                   f'Please select another professional.',
            related_id=external_ref_id
        )
        
        return jsonify({
            'success': True,
            'message': 'Referral declined. Advisor notified to select another professional.'
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/external-referrals/<int:external_ref_id>/complete', methods=['POST'])
def mark_external_referral_completed(external_ref_id):
    """Mark external referral as completed after session"""
    try:
        data = request.get_json()
        outcome_notes = data.get('outcome_notes', '')
        follow_up_recommended = data.get('follow_up_recommended', False)
        
        current = db.session.execute(
            text("""
                SELECT Student_Arid_No, Status, Appointment_Status, Professional_ID
                FROM External_Referrals
                WHERE External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        if current[2] != 'Confirmed':
            return jsonify({
                'success': False,
                'message': f'Cannot complete. Current appointment status: {current[2]}'
            }), 400
        
        db.session.execute(
            text("""
                UPDATE External_Referrals 
                SET Status = 'Completed',
                    Appointment_Status = 'Completed',
                    Completed_At = GETDATE(),
                    Professional_Notes = ISNULL(Professional_Notes, '') + CHAR(13) + CHAR(10) + 
                                        '--- Session Outcome ---' + CHAR(13) + CHAR(10) + :notes
                WHERE External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id, 'notes': outcome_notes}
        )
        
        # Add to history
        db.session.execute(
            text("""
                INSERT INTO External_Referral_History 
                (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                VALUES (:ref_id, 'Confirmed', 'Completed', 'Professional', :notes)
            """),
            {'ref_id': external_ref_id, 'notes': outcome_notes}
        )
        
        db.session.commit()
        
        # Notify student
        create_notification(
            student_arid_no=current[0],
            notification_type='External_Session_Completed',
            title='✅ Therapy Session Completed',
            message='Your therapy session has been marked as completed. '
                   f'{"Follow-up session recommended." if follow_up_recommended else "No further action required."}',
            related_id=external_ref_id
        )
        
        return jsonify({
            'success': True,
            'message': 'External referral marked as completed'
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/professional/update-availability/<int:professional_id>', methods=['POST'])
def update_professional_availability(professional_id):
    """Professional updates their available hours"""
    try:
        data = request.get_json()
        available_hours = data.get('available_hours')
        
        if not available_hours:
            return jsonify({'success': False, 'message': 'Available hours are required'}), 400
        
        db.session.execute(
            text("""
                UPDATE Mental_Health_Professionals
                SET Available_Hours = :hours
                WHERE Professional_ID = :id
            """),
            {'id': professional_id, 'hours': available_hours}
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Availability updated successfully'
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# EXTERNAL REFERRAL INITIATION (Advisor Side)
# ============================================================================

@external_referrals_bp.route('/external-referrals/initiate', methods=['POST'])
def initiate_external_referral():
    """Advisor initiates external referral to psychiatrist/psychologist"""
    try:
        data = request.get_json()
        
        student_arid_no = data.get('student_arid_no')
        advisor_id = data.get('advisor_id')
        professional_id = data.get('professional_id')
        original_referral_id = data.get('original_referral_id')
        issue_category = data.get('issue_category', 'Mental Health')
        referral_reason = data.get('referral_reason')
        urgency_level = data.get('urgency_level', 'Normal')
        preferred_date_start = data.get('preferred_date_start')
        preferred_date_end = data.get('preferred_date_end')
        advisor_notes = data.get('advisor_notes', '')
        student_concerns = data.get('student_concerns', '')
        
        # Validation
        if not all([student_arid_no, advisor_id, professional_id, referral_reason]):
            return jsonify({
                'success': False,
                'message': 'Student ARID, Advisor ID, Professional ID, and Referral Reason are required'
            }), 400
        
        # Check if student already has pending external referral with this professional
        existing = db.session.execute(
            text("""
                SELECT COUNT(*) FROM External_Referrals
                WHERE Student_Arid_No = :student_arid 
                AND Professional_ID = :professional_id
                AND Appointment_Status IN ('Pending', 'Proposed', 'Reschedule_Requested', 'Confirmed')
            """),
            {'student_arid': student_arid_no, 'professional_id': professional_id}
        ).scalar()
        
        if existing > 0:
            return jsonify({
                'success': False,
                'message': 'Pending external referral already exists for this student with this professional'
            }), 409
        
        # Get names for notifications
        advisor_result = db.session.execute(
            text("SELECT Full_Name FROM Advisors WHERE Advisor_ID = :id"),
            {'id': advisor_id}
        ).fetchone()
        advisor_name = advisor_result[0] if advisor_result else 'Your Advisor'
        
        professional_result = db.session.execute(
            text("SELECT Full_Name FROM Mental_Health_Professionals WHERE Professional_ID = :id"),
            {'id': professional_id}
        ).fetchone()
        professional_name = professional_result[0] if professional_result else 'Mental Health Professional'
        
        # Insert external referral - FIXED: Set Appointment_Status to 'Pending'
        result = db.session.execute(
            text("""
                INSERT INTO External_Referrals 
                (Original_Referral_ID, Student_Arid_No, Advisor_ID, Professional_ID,
                 Issue_Category, Referral_Reason, Urgency_Level, Status, Appointment_Status,
                 Preferred_Date_Start, Preferred_Date_End,
                 Advisor_Notes, Student_Concerns, Created_At)
                OUTPUT INSERTED.External_Ref_ID
                VALUES 
                (:original_id, :student_arid, :advisor_id, :professional_id,
                 :category, :reason, :urgency, 'Advisor_Initiated', 'Pending',
                 :date_start, :date_end,
                 :advisor_notes, :student_concerns, GETDATE())
            """),
            {
                'original_id': original_referral_id,
                'student_arid': student_arid_no,
                'advisor_id': advisor_id,
                'professional_id': professional_id,
                'category': issue_category,
                'reason': referral_reason,
                'urgency': urgency_level,
                'date_start': preferred_date_start,
                'date_end': preferred_date_end,
                'advisor_notes': advisor_notes,
                'student_concerns': student_concerns
            }
        )
        
        external_ref_id = result.scalar()
        
        # Add to history
        db.session.execute(
            text("""
                INSERT INTO External_Referral_History 
                (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                VALUES (:ref_id, NULL, 'Advisor_Initiated', 'Advisor', :notes)
            """),
            {'ref_id': external_ref_id, 'notes': f'Initiated by {advisor_name}. Urgency: {urgency_level}'}
        )
        
        db.session.commit()
        
        # Notify student
        create_notification(
            student_arid_no=student_arid_no,
            notification_type='External_Referral_Initiated',
            title='🩺 External Support Referral',
            message=f'{advisor_name} has referred you to {professional_name} ({issue_category}). '
                   f'We are coordinating with the professional to schedule your appointment. '
                   f'You will receive confirmation once a time slot is available.',
            related_id=external_ref_id
        )
        
        return jsonify({
            'success': True,
            'message': 'External referral initiated successfully',
            'external_ref_id': external_ref_id,
            'status': 'Advisor_Initiated',
            'appointment_status': 'Pending',
            'next_step': 'Professional will propose available time slots'
        }), 201
        
    except Exception as e:
        import traceback
        print(f"[Initiate External Referral Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/advisor/external-referrals/<int:advisor_id>', methods=['GET'])
def get_advisor_external_referrals(advisor_id):
    """Get all external referrals initiated by advisor"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID,
                    er.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Department,
                    er.Issue_Category,
                    er.Urgency_Level,
                    er.Status,
                    er.Appointment_Status,
                    er.Preferred_Date_Start,
                    er.Professional_Proposed_Date,
                    er.Final_Session_Date,
                    er.Created_At,
                    mp.Full_Name as Professional_Name,
                    mp.Designation,
                    mp.Clinic_Name,
                    dr.Severity_Label,
                    dr.Final_Stress_Percent,
                    dr.Final_Anxiety_Percent,
                    dr.Final_Depression_Percent
                FROM External_Referrals er
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                JOIN Mental_Health_Professionals mp ON er.Professional_ID = mp.Professional_ID
                LEFT JOIN (
                    SELECT Student_Arid_No, Severity_Label, 
                           Final_Stress_Percent, Final_Anxiety_Percent, 
                           Final_Depression_Percent,
                           ROW_NUMBER() OVER (PARTITION BY Student_Arid_No ORDER BY Session_Number DESC) as rn
                    FROM Diagnosis_Results
                ) dr ON er.Student_Arid_No = dr.Student_Arid_No AND dr.rn = 1
                WHERE er.Advisor_ID = :advisor_id
                ORDER BY 
                    CASE er.Appointment_Status
                        WHEN 'Pending' THEN 0
                        WHEN 'Proposed' THEN 1
                        WHEN 'Reschedule_Requested' THEN 2
                        WHEN 'Confirmed' THEN 3
                        ELSE 4
                    END,
                    er.Created_At DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        referrals = []
        for row in result.fetchall():
            referrals.append({
                'external_ref_id': row[0],
                'student_arid_no': row[1],
                'student_name': row[2],
                'department': row[3],
                'issue_category': row[4],
                'urgency_level': row[5],
                'status': row[6],
                'appointment_status': row[7],
                'preferred_date_start': row[8].isoformat() if row[8] else None,
                'professional_proposed_date': row[9].isoformat() if row[9] else None,
                'final_session_date': row[10].isoformat() if row[10] else None,
                'created_at': row[11].isoformat() if row[11] else None,
                'professional_name': row[12],
                'professional_designation': row[13],
                'clinic_name': row[14],
                'mental_health_context': {
                    'severity': row[15],
                    'stress_percent': float(row[16]) if row[16] else 0,
                    'anxiety_percent': float(row[17]) if row[17] else 0,
                    'depression_percent': float(row[18]) if row[18] else 0
                }
            })
        
        return jsonify({
            'success': True,
            'external_referrals': referrals
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/student/external-referrals/<arid_no>', methods=['GET'])
def get_student_external_referrals(arid_no):
    """Get external referrals for student to confirm/decline"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    er.External_Ref_ID,
                    er.Status,
                    er.Appointment_Status,
                    er.Issue_Category,
                    er.Referral_Reason,
                    er.Urgency_Level,
                    er.Preferred_Date_Start,
                    er.Preferred_Date_End,
                    er.Professional_Proposed_Date,
                    er.Final_Session_Date,
                    er.Advisor_Notes,
                    er.Professional_Notes,
                    er.Created_At,
                    mp.Professional_ID,
                    mp.Full_Name as Professional_Name,
                    mp.Designation,
                    mp.Specialization,
                    mp.Clinic_Name,
                    mp.Clinic_Address,
                    mp.Contact_Number,
                    adv.Full_Name as Advisor_Name
                FROM External_Referrals er
                JOIN Mental_Health_Professionals mp ON er.Professional_ID = mp.Professional_ID
                JOIN Advisors adv ON er.Advisor_ID = adv.Advisor_ID
                WHERE er.Student_Arid_No = :arid_no
                ORDER BY er.Created_At DESC
            """),
            {'arid_no': arid_no}
        )
        
        referrals = []
        for row in result.fetchall():
            referrals.append({
                'external_ref_id': row[0],
                'status': row[1],
                'appointment_status': row[2],
                'issue_category': row[3],
                'referral_reason': row[4],
                'urgency_level': row[5],
                'preferred_date_start': row[6].isoformat() if row[6] else None,
                'preferred_date_end': row[7].isoformat() if row[7] else None,
                'professional_proposed_date': row[8].isoformat() if row[8] else None,
                'final_session_date': row[9].isoformat() if row[9] else None,
                'advisor_notes': row[10],
                'professional_notes': row[11],
                'created_at': row[12].isoformat() if row[12] else None,
                'professional': {
                    'professional_id': row[13],
                    'full_name': row[14],
                    'designation': row[15],
                    'specialization': row[16],
                    'clinic_name': row[17],
                    'clinic_address': row[18],
                    'contact_number': row[19]
                },
                'advisor_name': row[20],
                'requires_action': row[2] == 'Proposed' and row[8] is not None
            })
        
        return jsonify({
            'success': True,
            'external_referrals': referrals,
            'pending_confirmation_count': len([r for r in referrals if r['requires_action']])
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# FIXED: Student confirm endpoint - updates Appointment_Status correctly
# ============================================================================
@external_referrals_bp.route('/external-referrals/<int:external_ref_id>/confirm', methods=['POST'])
def student_confirm_appointment(external_ref_id):
    """Student confirms or declines proposed appointment - FIXED"""
    try:
        data = request.get_json()
        confirmed = data.get('confirmed', True)
        decline_reason = data.get('decline_reason', '')
        
        current = db.session.execute(
            text("""
                SELECT er.Student_Arid_No, er.Advisor_ID, er.Professional_ID,
                       er.Status, er.Appointment_Status, er.Professional_Proposed_Date, 
                       mp.Full_Name as Professional_Name,
                       adv.Full_Name as Advisor_Name, s.First_Name + ' ' + s.Last_Name as Student_Name
                FROM External_Referrals er
                JOIN Mental_Health_Professionals mp ON er.Professional_ID = mp.Professional_ID
                JOIN Advisors adv ON er.Advisor_ID = adv.Advisor_ID
                JOIN Students s ON er.Student_Arid_No = s.Student_Arid_No
                WHERE er.External_Ref_ID = :ref_id
            """),
            {'ref_id': external_ref_id}
        ).fetchone()
        
        if not current:
            return jsonify({'success': False, 'message': 'Referral not found'}), 404
        
        appointment_status = current[4]
        
        # FIXED: Check Appointment_Status instead of Status
        if appointment_status not in ['Proposed', 'Reschedule_Requested']:
            return jsonify({
                'success': False,
                'message': f'Cannot confirm. Current appointment status: {appointment_status}'
            }), 400
        
        student_arid = current[0]
        advisor_id = current[1]
        professional_id = current[2]
        proposed_date = current[5]
        professional_name = current[6]
        advisor_name = current[7]
        student_name = current[8]
        
        if confirmed:
            # Student confirmed - FIXED: Update Appointment_Status to 'Confirmed'
            db.session.execute(
                text("""
                    UPDATE External_Referrals 
                    SET Status = 'Confirmed',
                        Appointment_Status = 'Confirmed',
                        Final_Session_Date = Professional_Proposed_Date,
                        Student_Confirmed_At = GETDATE(),
                        Is_Notified_Student = 1
                    WHERE External_Ref_ID = :ref_id
                """),
                {'ref_id': external_ref_id}
            )
            
            # Add to history
            db.session.execute(
                text("""
                    INSERT INTO External_Referral_History 
                    (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                    VALUES (:ref_id, :from_status, 'Confirmed', 'Student', 'Student confirmed appointment')
                """),
                {'ref_id': external_ref_id, 'from_status': appointment_status}
            )
            
            status_msg = 'Confirmed'
            next_step = 'Appointment scheduled'
            
            # Notify professional
            create_notification(
                student_arid_no=student_arid,
                notification_type='External_Session_Confirmed',
                title='✅ Session Confirmed',
                message=f'{student_name} has confirmed the appointment on {proposed_date}.',
                related_id=external_ref_id
            )
            
        else:
            # Student declined - FIXED: Set Appointment_Status back to 'Pending'
            db.session.execute(
                text("""
                    UPDATE External_Referrals 
                    SET Status = 'Pending_Professional_Confirmation',
                        Appointment_Status = 'Pending',
                        Student_Concerns = ISNULL(Student_Concerns, '') + CHAR(13) + CHAR(10) + 'Declined: ' + :reason
                    WHERE External_Ref_ID = :ref_id
                """),
                {'ref_id': external_ref_id, 'reason': decline_reason}
            )
            
            # Add to history
            db.session.execute(
                text("""
                    INSERT INTO External_Referral_History 
                    (External_Ref_ID, Status_From, Status_To, Changed_By, Notes)
                    VALUES (:ref_id, :from_status, 'Pending', 'Student', :reason)
                """),
                {'ref_id': external_ref_id, 'from_status': appointment_status, 'reason': f'Student declined: {decline_reason}'}
            )
            
            status_msg = 'Declined - Awaiting new proposal'
            next_step = 'Professional will propose new time'
            
            # Notify professional
            create_notification(
                student_arid_no=student_arid,
                notification_type='External_Session_Declined',
                title='❌ Session Declined',
                message=f'{student_name} declined the proposed time. Reason: {decline_reason}. Please propose new time.',
                related_id=external_ref_id
            )
        
        db.session.commit()
        
        # Notify advisor
        create_notification(
            student_arid_no=student_arid,
            notification_type='External_Student_Response',
            title=f'{"✅" if confirmed else "❌"} Student {"Confirmed" if confirmed else "Declined"}',
            message=f'{student_name} has {"confirmed" if confirmed else "declined"} the session with {professional_name}.',
            related_id=external_ref_id
        )
        
        return jsonify({
            'success': True,
            'message': f'Appointment {status_msg}',
            'status': 'Confirmed' if confirmed else 'Pending_Professional_Confirmation',
            'appointment_status': 'Confirmed' if confirmed else 'Pending',
            'next_step': next_step
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Student Confirm Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@external_referrals_bp.route('/external-referrals/<int:external_ref_id>/history', methods=['GET'])
def get_referral_history(external_ref_id):
    """Get status history for an external referral"""
    try:
        result = db.session.execute(
            text("""
                SELECT Status_From, Status_To, Changed_By, Changed_At, Notes
                FROM External_Referral_History
                WHERE External_Ref_ID = :ref_id
                ORDER BY Changed_At ASC
            """),
            {'ref_id': external_ref_id}
        )
        
        history = []
        for row in result.fetchall():
            history.append({
                'status_from': row[0],
                'status_to': row[1],
                'changed_by': row[2],
                'changed_at': row[3].isoformat() if row[3] else None,
                'notes': row[4]
            })
        
        return jsonify({
            'success': True,
            'history': history
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500