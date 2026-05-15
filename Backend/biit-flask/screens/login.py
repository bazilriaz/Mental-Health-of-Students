from flask import Blueprint, request, jsonify
from flask_cors import cross_origin
from sqlalchemy import text
from config import db
from datetime import datetime, timedelta
import random
import jwt
import os
from functools import wraps
from werkzeug.security import generate_password_hash  # ADDED for password hashing

login_bp = Blueprint('login', __name__)

# ==================== CONFIGURATION ====================
JWT_SECRET = os.environ.get('JWT_SECRET', 'your-secret-key-change-in-production')

def generate_token(user_id, role, user_type):
    """Generate JWT token for authentication"""
    payload = {
        'user_id': user_id,
        'role': role,
        'user_type': user_type,
        'exp': datetime.utcnow() + timedelta(hours=24),
        'iat': datetime.utcnow()
    }
    return jwt.encode(payload, JWT_SECRET, algorithm='HS256')

def token_required(f):
    """Decorator to verify JWT token"""
    @wraps(f)
    def decorated(*args, **kwargs):
        token = None
        if 'Authorization' in request.headers:
            auth_header = request.headers['Authorization']
            try:
                token = auth_header.split(" ")[1]
            except IndexError:
                return jsonify({'success': False, 'message': 'Token format invalid'}), 401
        
        if not token:
            return jsonify({'success': False, 'message': 'Token is missing'}), 401
        
        try:
            data = jwt.decode(token, JWT_SECRET, algorithms=['HS256'])
            current_user = {
                'user_id': data['user_id'],
                'role': data['role'],
                'user_type': data['user_type']
            }
        except jwt.ExpiredSignatureError:
            return jsonify({'success': False, 'message': 'Token has expired'}), 401
        except jwt.InvalidTokenError:
            return jsonify({'success': False, 'message': 'Token is invalid'}), 401
            
        return f(current_user, *args, **kwargs)
    return decorated

def admin_required(f):
    """Decorator to verify admin role"""
    @wraps(f)
    def decorated(current_user, *args, **kwargs):
        if current_user['role'] not in ['admin', 'super_admin']:
            return jsonify({'success': False, 'message': 'Admin privileges required'}), 403
        return f(current_user, *args, **kwargs)
    return decorated

# ==================== STUDENT LOGIN WITH OTP ====================

@login_bp.route('/login', methods=['POST', 'OPTIONS'])
@cross_origin()
def student_login():
    """
    Student login with ARID No and Password
    Returns: OTP required for verification
    """
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        password = data.get('password')
        
        if not arid_no or not password:
            return jsonify({'success': False, 'message': 'ARID No and password required'}), 400
        
        # Check student credentials
        result = db.session.execute(
            text("""
                SELECT Student_Arid_No, First_Name, Last_Name, Email, 
                       Department, Current_Semester, DOB, Family_Income
                FROM Students 
                WHERE Student_Arid_No = :arid AND Password_Hash = :pwd
            """),
            {'arid': arid_no, 'pwd': password}
        )
        student = result.fetchone()
        
        if not student:
            return jsonify({'success': False, 'message': 'Invalid ARID No or password'}), 401
        
        # Check if student has completed assessments
        latest_diagnosis = db.session.execute(
            text("""
                SELECT TOP 1 Session_Number, Date_Taken
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Session_Number DESC, Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        redirect_to = 'screening'
        last_session = 0
        has_completed_assessment = False
        
        if latest_diagnosis:
            last_session = latest_diagnosis[0] or 0
            if last_session > 0:
                has_completed_assessment = True
                redirect_to = 'dashboard'
        
        # Generate OTP
        otp = str(random.randint(100000, 999999))
        expires_at = datetime.utcnow() + timedelta(minutes=5)
        
        db.session.execute(
            text("INSERT INTO Login_OTP (arid_no, otp, expires_at) VALUES (:arid, :otp, :expires_at)"),
            {'arid': arid_no, 'otp': otp, 'expires_at': expires_at}
        )
        db.session.commit()
        
        token = generate_token(student[0], 'student', 'student')
        
        is_profile_complete = student[6] is not None and student[7] is not None
        
        return jsonify({
            'success': True,
            'require_otp': True,
            'token': token,
            'message': f'OTP sent to your email (for testing: {otp})',
            'redirect_to': redirect_to,
            'last_session': last_session,
            'has_completed_assessment': has_completed_assessment,
            'student': {
                'arid_no': student[0],
                'first_name': student[1],
                'last_name': student[2],
                'email': student[3],
                'department': student[4],
                'semester': student[5],
                'is_profile_complete': is_profile_complete,
                'role': 'student'
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Student Login Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': f'Server error: {str(e)}'}), 500

@login_bp.route('/verify-otp', methods=['POST', 'OPTIONS'])
@cross_origin()
def verify_otp():
    """Verify OTP for student login"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        otp = data.get('otp')
        
        if not arid_no or not otp:
            return jsonify({'success': False, 'message': 'ARID No and OTP required'}), 400

        record = db.session.execute(
            text("""
                SELECT TOP 1 otp, expires_at 
                FROM Login_OTP 
                WHERE arid_no = :arid 
                ORDER BY id DESC
            """),
            {'arid': arid_no}
        ).fetchone()

        if not record:
            return jsonify({'success': False, 'message': 'OTP not found'}), 404

        if datetime.utcnow() > record[1]:
            return jsonify({'success': False, 'message': 'OTP expired'}), 400

        if otp != record[0]:
            return jsonify({'success': False, 'message': 'Incorrect OTP'}), 400

        db.session.execute(
            text("DELETE FROM Login_OTP WHERE arid_no = :arid"), 
            {'arid': arid_no}
        )
        db.session.commit()

        return jsonify({
            'success': True, 
            'message': 'OTP verified successfully'
        }), 200

    except Exception as e:
        import traceback
        print(f"[OTP Verify Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': f'Server error: {str(e)}'}), 500

# ==================== ADVISOR LOGIN ====================

@login_bp.route('/advisor/login', methods=['POST', 'OPTIONS'])
@cross_origin()
def advisor_login():
    """Advisor login with email and password"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        email = data.get('email')
        password = data.get('password')
        
        if not email or not password:
            return jsonify({
                'success': False, 
                'message': 'Email and password required'
            }), 400
        
        result = db.session.execute(
            text("""
                SELECT Advisor_ID, Full_Name, Email, Phone,
                       Department, Specialization, Office_Location, Available_Hours
                FROM Advisors 
                WHERE Email = :email AND Password_Hash = :pwd AND Is_Active = 1
            """),
            {'email': email, 'pwd': password}
        )
        advisor = result.fetchone()
        
        if not advisor:
            return jsonify({
                'success': False, 
                'message': 'Invalid email or password'
            }), 401
        
        token = generate_token(advisor[0], 'advisor', 'advisor')
        
        return jsonify({
            'success': True,
            'message': 'Advisor login successful',
            'token': token,
            'advisor': {
                'advisor_id': advisor[0],
                'full_name': advisor[1],
                'email': advisor[2],
                'contact_no': advisor[3],
                'department': advisor[4],
                'expertise': advisor[5],
                'office_location': advisor[6],
                'availability': advisor[7]
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Advisor Login Error] {traceback.format_exc()}")
        return jsonify({
            'success': False, 
            'message': f'Server error: {str(e)}'
        }), 500

# ==================== PROFESSIONAL LOGIN ====================
# Replace this in your login.py file

@login_bp.route('/professional/request-pin', methods=['POST', 'OPTIONS'])
@cross_origin()
def request_professional_pin():
    """Request PIN for professional login"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        email = data.get('email', '').strip()
        
        if not email:
            return jsonify({'success': False, 'message': 'Email required'}), 400
        
        # Use correct table name: Mental_Health_Professionals
        result = db.session.execute(
            text("""
                SELECT Professional_ID, Full_Name, Email
                FROM Mental_Health_Professionals
                WHERE Email = :email AND Is_Active = 1
            """),
            {'email': email}
        )
        professional = result.fetchone()
        
        if not professional:
            return jsonify({'success': False, 'message': 'Professional not found'}), 404
        
        # Generate 6-digit PIN
        pin = str(random.randint(100000, 999999))
        
        # Use GETDATE() for SQL Server (local time) to match SQL Server time
        expires_at = datetime.utcnow() + timedelta(minutes=10)
        
        # Update the professional record with PIN
        db.session.execute(
            text("""
                UPDATE Mental_Health_Professionals 
                SET Temp_PIN = :pin, PIN_Expiry = DATEADD(minute, 10, GETDATE())
                WHERE Professional_ID = :pid
            """),
            {'pid': professional[0], 'pin': pin}
        )
        db.session.commit()
        
        print(f"[DEBUG] PIN generated for {email}: {pin}")  # Debug log
        
        return jsonify({
            'success': True,
            'message': 'PIN sent to your email',
            'demo_pin': pin  # Remove this in production!
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Professional PIN Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/professional/login', methods=['POST', 'OPTIONS'])
@cross_origin()
def professional_login():
    """Professional login with email and PIN"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        email = data.get('email', '').strip().lower()
        pin = str(data.get('pin', '')).strip()  # Convert to string and strip whitespace
        
        if not email or not pin:
            return jsonify({
                'success': False, 
                'message': 'Email and PIN required'
            }), 400
        
        # Debug logging
        print(f"[DEBUG] Login attempt - Email: {email}, PIN: {pin}")
        
        # Get professional with matching email and valid PIN
        result = db.session.execute(
            text("""
                SELECT Professional_ID, Full_Name, Email, Designation, Specialization,
                       Temp_PIN, PIN_Expiry
                FROM Mental_Health_Professionals
                WHERE LOWER(Email) = LOWER(:email) 
                AND Is_Active = 1
            """),
            {'email': email}
        )
        professional = result.fetchone()
        
        if not professional:
            print(f"[DEBUG] Professional not found: {email}")
            return jsonify({
                'success': False, 
                'message': 'Professional not found'
            }), 404
        
        # Debug logging
        print(f"[DEBUG] Found professional: {professional[1]}")
        print(f"[DEBUG] Stored PIN: {professional[5]}, Expiry: {professional[6]}")
        print(f"[DEBUG] Current time: {datetime.utcnow()}")
        
        # Check if PIN matches
        stored_pin = str(professional[5]) if professional[5] else ''
        if pin != stored_pin:
            print(f"[DEBUG] PIN mismatch - Provided: {pin}, Stored: {stored_pin}")
            return jsonify({
                'success': False, 
                'message': 'Invalid PIN'
            }), 401
        
        # Check if PIN expired
        if professional[6] is None or datetime.utcnow() > professional[6]:
            print(f"[DEBUG] PIN expired or no expiry")
            return jsonify({
                'success': False, 
                'message': 'PIN expired'
            }), 401
        
        # Clear the PIN after successful login
        db.session.execute(
            text("""
                UPDATE Mental_Health_Professionals 
                SET Temp_PIN = NULL, PIN_Expiry = NULL, Last_Login = GETDATE()
                WHERE Professional_ID = :pid
            """),
            {'pid': professional[0]}
        )
        db.session.commit()
        
        token = generate_token(professional[0], 'professional', 'professional')
        
        return jsonify({
            'success': True,
            'message': 'Professional login successful',
            'token': token,
            'professional': {
                'professional_id': professional[0],
                'full_name': professional[1],
                'email': professional[2],
                'designation': professional[3],
                'specialization': professional[4]
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Professional Login Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500
# ==================== ADMIN LOGIN ====================

@login_bp.route('/admin/login', methods=['POST', 'OPTIONS'])
@cross_origin()
def admin_login():
    """Admin login with username/email and password"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        username = data.get('username') or data.get('email')
        password = data.get('password')
        
        if not username or not password:
            return jsonify({
                'success': False, 
                'message': 'Username and password required'
            }), 400
        
        result = db.session.execute(
            text("""
                SELECT Admin_ID, Admin_Name, Email, Password_Hash, Role, 
                       Department
                FROM Admins 
                WHERE (Email = :username OR Admin_Name = :username)
            """),
            {'username': username}
        )
        admin = result.fetchone()
        
        if not admin:
            return jsonify({
                'success': False, 
                'message': 'Invalid credentials'
            }), 401
        
        if password != admin[3]:
            return jsonify({
                'success': False, 
                'message': 'Invalid credentials'
            }), 401
        
        db.session.execute(
            text("UPDATE Admins SET Last_Login = GETDATE() WHERE Admin_ID = :aid"),
            {'aid': admin[0]}
        )
        db.session.commit()
        
        token = generate_token(admin[0], admin[4], 'admin')
        
        return jsonify({
            'success': True,
            'message': 'Admin login successful',
            'token': token,
            'user': {
                'id': admin[0],
                'first_name': admin[1],
                'email': admin[2],
                'role': admin[4],
                'department': admin[5],
                'is_profile_complete': True
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Admin Login Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== ADMIN ENDPOINTS (Protected) ====================

@login_bp.route('/admin/students', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_all_students(current_user):
    """Get all students for admin dashboard"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    s.Student_Arid_No,
                    s.First_Name,
                    s.Last_Name,
                    s.Email,
                    s.Gender,
                    s.DOB,
                    s.Department,
                    s.Current_Semester,
                    s.CGPA,
                    s.Advisor_ID,
                    s.Created_At,
                    s.Family_Income,
                    s.Living_Arrangement
                FROM Students s
                ORDER BY s.Created_At DESC
            """)
        )
        
        columns = result.keys()
        students = [dict(zip(columns, row)) for row in result.fetchall()]
        
        for student in students:
            if student.get('Advisor_ID'):
                advisor_result = db.session.execute(
                    text("SELECT Full_Name FROM Advisors WHERE Advisor_ID = :aid"),
                    {'aid': student['Advisor_ID']}
                ).fetchone()
                student['Advisor_Name'] = advisor_result[0] if advisor_result else 'Not Assigned'
            else:
                student['Advisor_Name'] = 'Not Assigned'
            
            student['Is_Profile_Complete'] = student.get('DOB') is not None and student.get('Family_Income') is not None
        
        return jsonify({
            'success': True,
            'count': len(students),
            'students': students
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Students Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== NEW: ADD STUDENT (POST) ====================
@login_bp.route('/admin/students', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def add_student(current_user):
    """Add a new student - Admin only fills required fields, student completes profile later"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        # Required fields only
        required_fields = ['Student_Arid_No', 'First_Name', 'Last_Name', 'Email', 'Password']
        for field in required_fields:
            if field not in data or not data[field]:
                return jsonify({'success': False, 'message': f'{field} is required'}), 400
        
        # Check if student already exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': data['Student_Arid_No']}
        ).fetchone()
        
        if existing:
            return jsonify({'success': False, 'message': 'Student with this ARID already exists'}), 409
        
        # Check if email already exists
        existing_email = db.session.execute(
            text("SELECT 1 FROM Students WHERE Email = :email"),
            {'email': data['Email']}
        ).fetchone()
        
        if existing_email:
            return jsonify({'success': False, 'message': 'Student with this email already exists'}), 409
        
        # Hash password
        password_hash = generate_password_hash(data['Password'])
        
        # Insert student with ONLY required fields - everything else is NULL
        # Removed Is_Profile_Complete column
        db.session.execute(text("""
            INSERT INTO Students (
                Student_Arid_No, First_Name, Last_Name, Email, Password_Hash,
                Department, Admission_Session, Current_Semester, CGPA, Gender,
                Advisor_ID, DOB, Family_Income, Living_Arrangement, 
                Mother_Status, Father_Status, Brother_Count, Sister_Count,
                Birth_Order, Guardian_Income_Range, Relationship_Status,
                Created_At
            ) VALUES (
                :arid, :first_name, :last_name, :email, :password_hash,
                NULL, NULL, NULL, NULL, NULL,
                NULL, NULL, NULL, NULL,
                NULL, NULL, NULL, NULL,
                NULL, NULL, NULL,
                GETDATE()
            )
        """), {
            'arid': data['Student_Arid_No'],
            'first_name': data['First_Name'],
            'last_name': data['Last_Name'],
            'email': data['Email'],
            'password_hash': password_hash
        })
        
        db.session.commit()
        
        return jsonify({
            'success': True, 
            'message': 'Student added successfully. Student will complete their profile after first login.',
            'student_arid_no': data['Student_Arid_No']
        }), 201
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Add Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== NEW: UPDATE STUDENT (PUT) ====================

@login_bp.route('/admin/students/<arid_no>', methods=['PUT', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def update_student(current_user, arid_no):
    """Update existing student"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        # Check if student exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        # Build dynamic update query
        update_fields = []
        params = {'arid': arid_no}
        
        field_mapping = {
            'First_Name': 'First_Name',
            'Last_Name': 'Last_Name',
            'Email': 'Email',
            'Department': 'Department',
            'Current_Semester': 'Current_Semester',
            'CGPA': 'CGPA',
            'Gender': 'Gender',
            'Advisor_ID': 'Advisor_ID',
            'DOB': 'DOB',
            'Family_Income': 'Family_Income',
            'Living_Arrangement': 'Living_Arrangement'
        }
        
        for key, db_field in field_mapping.items():
            if key in data and data[key] is not None:
                update_fields.append(f"{db_field} = :{key.lower()}")
                params[key.lower()] = data[key]
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"UPDATE Students SET {', '.join(update_fields)} WHERE Student_Arid_No = :arid"
        db.session.execute(text(query), params)
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Student updated successfully'
        }), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Update Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== NEW: DELETE STUDENT (DELETE) ====================

@login_bp.route('/admin/students/<arid_no>', methods=['DELETE', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def delete_student(current_user, arid_no):
    """Delete student and all associated data"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        # Check if student exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        # Delete related records first (order matters for foreign keys)
        related_tables = [
            'Daily_Checkins',
            'Weekly_Checkins',
            'Student_Active_Remedies',
            'Student_Responses',
            'Diagnosis_Results',
            'Student_Sessions',
            'Student_Alerts',
            'Notifications',
            'External_Referral_History',
            'Advisor_Referrals',
            'Advisor_Appointments'
        ]
        
        for table in related_tables:
            try:
                db.session.execute(
                    text(f"DELETE FROM {table} WHERE Student_Arid_No = :arid"),
                    {'arid': arid_no}
                )
            except Exception as table_error:
                print(f"Warning: Could not delete from {table}: {table_error}")
        
        # Finally delete student
        db.session.execute(
            text("DELETE FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Student {arid_no} deleted successfully'
        }), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Delete Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== REST OF YOUR EXISTING ENDPOINTS ====================

@login_bp.route('/admin/advisors', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_all_advisors(current_user):
    """Get all advisors for admin dashboard with their assigned students"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    a.Advisor_ID,
                    a.Full_Name,
                    a.Email,
                    a.Department,
                    a.Phone,
                    a.Office_Location,
                    a.Specialization
                FROM Advisors a
                WHERE a.Is_Active = 1
                ORDER BY a.Full_Name
            """)
        )
        
        columns = result.keys()
        advisors = [dict(zip(columns, row)) for row in result.fetchall()]
        
        for advisor in advisors:
            students_result = db.session.execute(
                text("""
                    SELECT 
                        s.Student_Arid_No,
                        s.First_Name + ' ' + s.Last_Name as Student_Name,
                        s.Email,
                        'Not Assessed' as Risk_Level,
                        NULL as Last_Assessment_Date
                    FROM Students s
                    WHERE s.Advisor_ID = :aid
                """),
                {'aid': advisor['Advisor_ID']}
            )
            
            students_columns = students_result.keys()
            advisor['assigned_students'] = [
                dict(zip(students_columns, row)) 
                for row in students_result.fetchall()
            ]
            
            referrals_result = db.session.execute(
                text("""
                    SELECT 
                        ar.Referral_ID,
                        ar.Student_Arid_No,
                        s.First_Name + ' ' + s.Last_Name as Student_Name,
                        ar.Issue_Category,
                        ar.Referral_Reason,
                        ar.Referral_Date,
                        ar.Status,
                        ar.Advisor_Notes
                    FROM Advisor_Referrals ar
                    JOIN Students s ON ar.Student_Arid_No = s.Student_Arid_No
                    WHERE ar.Advisor_ID = :aid AND ar.Status IN ('Pending', 'In Progress')
                    ORDER BY ar.Referral_Date DESC
                """),
                {'aid': advisor['Advisor_ID']}
            )
            
            referrals_columns = referrals_result.keys()
            advisor['pending_referrals'] = [
                dict(zip(referrals_columns, row))
                for row in referrals_result.fetchall()
            ]
        
        return jsonify({
            'success': True,
            'count': len(advisors),
            'advisors': advisors
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Advisors Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/admin/assessments', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_all_assessments(current_user):
    """Get all assessments for admin dashboard"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    dr.Result_ID,
                    dr.Student_Arid_No,
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Email,
                    NULL as Category_ID,
                    'General' as Category_Name,
                    dr.Date_Taken as Assessment_Date,
                    dr.Session_Number,
                    'Unknown' as Risk_Level,
                    0 as Risk_Score,
                    0 as Deep_Dive_Completed,
                    0 as Needs_Deep_Dive
                FROM Diagnosis_Results dr
                JOIN Students s ON dr.Student_Arid_No = s.Student_Arid_No
                ORDER BY dr.Date_Taken DESC
            """)
        )
        
        columns = result.keys()
        assessments = [dict(zip(columns, row)) for row in result.fetchall()]
        
        return jsonify({
            'success': True,
            'count': len(assessments),
            'assessments': assessments
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Assessments Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/admin/dashboard-stats', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_dashboard_stats(current_user):
    """Get dashboard statistics for admin"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        stats = {}
        
        result = db.session.execute(
            text("SELECT COUNT(*) FROM Students")
        )
        stats['total_students'] = result.fetchone()[0]
        
        result = db.session.execute(
            text("SELECT COUNT(*) FROM Advisors WHERE Is_Active = 1")
        )
        stats['total_advisors'] = result.fetchone()[0]
        
        result = db.session.execute(
            text("SELECT COUNT(*) FROM Diagnosis_Results")
        )
        stats['total_assessments'] = result.fetchone()[0]
        
        stats['risk_distribution'] = []
        
        result = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Diagnosis_Results 
                WHERE Date_Taken >= DATEADD(day, -7, GETDATE())
            """)
        )
        stats['recent_assessments'] = result.fetchone()[0]
        
        stats['pending_deep_dives'] = 0
        
        result = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Advisor_Referrals 
                WHERE Status IN ('Pending', 'In Progress')
            """)
        )
        stats['pending_referrals'] = result.fetchone()[0]
        
        return jsonify({
            'success': True,
            'stats': stats
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Dashboard Stats Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== FIXED: STUDENT ASSESSMENTS WITH CALCULATED RISK ====================

@login_bp.route('/admin/student/<arid_no>/assessments', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_student_assessments(current_user, arid_no):
    """Get all assessments for a specific student with CALCULATED risk levels"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        # Get all sessions for this student
        result = db.session.execute(
            text("""
                SELECT DISTINCT
                    dr.Session_Number,
                    dr.Date_Taken as Assessment_Date
                FROM Diagnosis_Results dr
                WHERE dr.Student_Arid_No = :arid
                ORDER BY dr.Session_Number DESC
            """),
            {'arid': arid_no}
        )
        
        sessions = []
        for row in result.fetchall():
            session_num = row[0]
            session_date = row[1]
            
            # Calculate risk for this session from ACTUAL RESPONSES
            risk_result = db.session.execute(
                text("""
                    SELECT 
                        qb.Target_Disease,
                        qb.Question_Weight,
                        r.Response_Value
                    FROM Responses r
                    JOIN Question_Bank qb ON r.Question_ID = qb.Question_ID
                    WHERE r.Student_Arid_No = :arid AND r.Session_Number = :session
                """),
                {'arid': arid_no, 'session': session_num}
            )
            
            disease_scores = {'Stress': 0, 'Anxiety': 0, 'Depression': 0}
            disease_max = {'Stress': 0, 'Anxiety': 0, 'Depression': 0}
            
            for risk_row in risk_result.fetchall():
                target = risk_row[0] or 'Stress'
                weight = float(risk_row[1] or 1.0)
                value = float(risk_row[2] or 0)
                
                if target in disease_scores:
                    disease_scores[target] += value * weight
                    disease_max[target] += 4.0 * weight
            
            # Calculate percentages
            risk_percentages = {}
            for disease in disease_scores:
                if disease_max[disease] > 0:
                    percentage = (disease_scores[disease] / disease_max[disease]) * 100
                else:
                    percentage = 0
                risk_percentages[disease] = round(percentage, 1)
            
            # Determine overall risk based on highest percentage
            max_percentage = max(risk_percentages.values()) if risk_percentages else 0
            if max_percentage >= 75:
                overall_risk = 'Critical'
            elif max_percentage >= 50:
                overall_risk = 'High'
            elif max_percentage >= 25:
                overall_risk = 'Moderate'
            else:
                overall_risk = 'Low'
            
            sessions.append({
                'Result_ID': f"{arid_no}_{session_num}",
                'Category_Name': 'General Screening',
                'Assessment_Date': session_date.isoformat() if session_date else None,
                'Session_Number': session_num,
                'Risk_Level': overall_risk,
                'Risk_Score': round(max_percentage, 1),
                'Risk_Percentages': risk_percentages,
                'Deep_Dive_Completed': False,
                'Needs_Deep_Dive': max_percentage >= 50
            })
        
        return jsonify({
            'success': True,
            'assessments': sessions
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Student Assessments Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== NEW: SESSION DETAILS ENDPOINT ====================

@login_bp.route('/admin/student/<arid_no>/session/<int:session_number>/details', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_session_details(current_user, arid_no, session_number):
    """Get detailed session results with questions, answers, and risk calculation"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        # Get all responses for this session with question details
        result = db.session.execute(
            text("""
                SELECT 
                    r.Response_ID,
                    r.Question_ID,
                    qb.Question_Text,
                    qb.Category_ID,
                    c.Category_Name,
                    qb.Target_Disease,
                    qb.Question_Weight,
                    r.Response_Value,
                    r.Response_Text,
                    r.Answer_Option
                FROM Responses r
                JOIN Question_Bank qb ON r.Question_ID = qb.Question_ID
                LEFT JOIN Categories c ON qb.Category_ID = c.Category_ID
                WHERE r.Student_Arid_No = :arid AND r.Session_Number = :session
                ORDER BY r.Response_ID
            """),
            {'arid': arid_no, 'session': session_number}
        )
        
        columns = result.keys()
        responses = [dict(zip(columns, row)) for row in result.fetchall()]
        
        # Calculate risk scores by disease
        disease_scores = {'Stress': 0, 'Anxiety': 0, 'Depression': 0}
        disease_max = {'Stress': 0, 'Anxiety': 0, 'Depression': 0}
        disease_questions = {'Stress': [], 'Anxiety': [], 'Depression': []}
        
        for response in responses:
            target = response.get('Target_Disease', 'Stress')
            weight = float(response.get('Question_Weight', 1.0))
            answer_value = response.get('Response_Value', 0) or 0
            
            if target in disease_scores:
                disease_scores[target] += float(answer_value) * weight
                disease_max[target] += 4.0 * weight
                disease_questions[target].append({
                    'question': response['Question_Text'],
                    'answer': response.get('Answer_Option', 'N/A'),
                    'value': answer_value,
                    'weight': weight,
                    'category': response.get('Category_Name', 'General')
                })
        
        # Calculate percentages
        risk_percentages = {}
        for disease in disease_scores:
            if disease_max[disease] > 0:
                percentage = (disease_scores[disease] / disease_max[disease]) * 100
            else:
                percentage = 0
            risk_percentages[disease] = round(percentage, 1)
        
        # Determine overall risk level
        max_percentage = max(risk_percentages.values()) if risk_percentages else 0
        if max_percentage >= 75:
            overall_risk = 'Critical'
        elif max_percentage >= 50:
            overall_risk = 'High'
        elif max_percentage >= 25:
            overall_risk = 'Moderate'
        else:
            overall_risk = 'Low'
        
        # Get session date
        date_result = db.session.execute(
            text("""
                SELECT MAX(Date_Taken) 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid AND Session_Number = :session
            """),
            {'arid': arid_no, 'session': session_number}
        ).fetchone()
        
        return jsonify({
            'success': True,
            'session_number': session_number,
            'session_date': date_result[0].isoformat() if date_result and date_result[0] else None,
            'student_arid': arid_no,
            'risk_level': overall_risk,
            'risk_percentages': risk_percentages,
            'total_questions': len(responses),
            'disease_breakdown': {
                disease: {
                    'score': round(disease_scores[disease], 2),
                    'max_possible': round(disease_max[disease], 2),
                    'percentage': risk_percentages[disease],
                    'questions_answered': len(disease_questions[disease]),
                    'details': disease_questions[disease]
                }
                for disease in disease_scores
            },
            'all_responses': responses
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Session Details Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/admin/referral', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def create_referral(current_user):
    """Create a new advisor referral"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        student_arid = data.get('student_arid_no')
        advisor_id = data.get('advisor_id')
        issue_category = data.get('issue_category')
        referral_reason = data.get('referral_reason')
        
        if not all([student_arid, advisor_id, issue_category, referral_reason]):
            return jsonify({
                'success': False,
                'message': 'Missing required fields'
            }), 400
        
        db.session.execute(
            text("""
                INSERT INTO Advisor_Referrals 
                (Student_Arid_No, Advisor_ID, Issue_Category, Referral_Reason, 
                 Referral_Date, Status, Created_By)
                VALUES 
                (:student_arid, :advisor_id, :issue_category, :referral_reason,
                 GETDATE(), 'Pending', :created_by)
            """),
            {
                'student_arid': student_arid,
                'advisor_id': advisor_id,
                'issue_category': issue_category,
                'referral_reason': referral_reason,
                'created_by': current_user['user_id']
            }
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Referral created successfully'
        }), 201
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Create Referral Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/admin/questions', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def add_question(current_user):
    """Add new question to Question_Bank"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        question_type = data.get('question_type')
        question_text = data.get('question_text')
        category_id = data.get('category_id')
        
        if not all([question_type, question_text, category_id]):
            return jsonify({
                'success': False, 
                'message': 'Missing required fields'
            }), 400
        
        input_type = data.get('input_type', 'MCQ')
        target_disease = data.get('target_disease', 'Stress')
        options_json = data.get('options_json', '{"Never": 0, "Rarely": 1, "Sometimes": 2, "Often": 3, "Always": 4}')
        question_weight = data.get('question_weight', 1.00)
        is_critical = data.get('is_critical', 0)
        
        sub_category_id = data.get('sub_category_id')
        parent_question_id = data.get('parent_question_id')
        trigger_option = data.get('trigger_option')
        question_level = data.get('question_level')
        max_depth = data.get('max_depth', 5)
        
        if question_type == 'DeepDive':
            if not all([sub_category_id, parent_question_id, trigger_option]):
                return jsonify({
                    'success': False,
                    'message': 'DeepDive requires sub_category_id, parent_question_id, trigger_option'
                }), 400
        
        db.session.execute(
            text("""
                INSERT INTO Question_Bank 
                (Question_Type, Category_ID, Sub_Category_ID, Question_Text,
                 Input_Type, Target_Disease, Options_JSON, Is_Active,
                 Question_Weight, Parent_Question_ID, Trigger_Option,
                 Question_Level, Is_Critical, Max_Depth)
                VALUES 
                (:qtype, :cat_id, :sub_cat, :qtext, :input_type, :target,
                 :options, 1, :weight, :parent, :trigger, :level, :critical, :depth)
            """),
            {
                'qtype': question_type,
                'cat_id': category_id,
                'sub_cat': sub_category_id if question_type == 'DeepDive' else None,
                'qtext': question_text,
                'input_type': input_type,
                'target': target_disease,
                'options': options_json,
                'weight': question_weight,
                'parent': parent_question_id if question_type == 'DeepDive' else None,
                'trigger': trigger_option if question_type == 'DeepDive' else None,
                'level': question_level if question_type == 'DeepDive' else None,
                'critical': is_critical,
                'depth': max_depth if question_type == 'DeepDive' else None
            }
        )
        db.session.commit()
        
        result = db.session.execute(text("SELECT @@IDENTITY"))
        new_id = result.fetchone()[0]
        
        return jsonify({
            'success': True,
            'message': f'{question_type} question added successfully',
            'question_id': new_id
        }), 201
        
    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500

@login_bp.route('/admin/questions', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_questions(current_user):
    """Get all questions from Question_Bank"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        question_type = request.args.get('type', 'all')
        
        if question_type == 'all':
            result = db.session.execute(
                text("""
                    SELECT qb.*, c.Category_Name
                    FROM Question_Bank qb
                    LEFT JOIN Categories c ON qb.Category_ID = c.Category_ID
                    ORDER BY qb.Question_Type, qb.Category_ID, qb.Question_ID
                """)
            )
        else:
            result = db.session.execute(
                text("""
                    SELECT qb.*, c.Category_Name
                    FROM Question_Bank qb
                    LEFT JOIN Categories c ON qb.Category_ID = c.Category_ID
                    WHERE qb.Question_Type = :qtype
                    ORDER BY qb.Category_ID, qb.Question_ID
                """),
                {'qtype': question_type}
            )
        
        columns = result.keys()
        questions = [dict(zip(columns, row)) for row in result.fetchall()]
        
        return jsonify({
            'success': True,
            'count': len(questions),
            'questions': questions
        }), 200
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== STUDENT SESSIONS ENDPOINT ====================

@login_bp.route('/student/sessions/<arid_no>', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
def get_student_sessions(current_user, arid_no):
    """Get all sessions for a student"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT DISTINCT
                    Session_Number as session_number,
                    Date_Taken as date
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Session_Number DESC
            """),
            {'arid': arid_no}
        )
        
        columns = result.keys()
        sessions = [dict(zip(columns, row)) for row in result.fetchall()]
        
        return jsonify({
            'success': True,
            'sessions': sessions
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Student Sessions Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

# ==================== UTILITY ENDPOINTS ====================

@login_bp.route('/student/next-session/<arid_no>', methods=['GET', 'OPTIONS'])
@cross_origin()
def get_next_session(arid_no):
    """Get the next session number for a student"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT MAX(Session_Number) 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid
            """),
            {'arid': arid_no}
        )
        
        current_max = result.fetchone()[0] or 0
        next_session = current_max + 1
        
        return jsonify({
            'success': True,
            'next_session': next_session,
            'current_session': current_max
        })
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500
    # ==================== MONITOR LOGIN ====================

@login_bp.route('/monitor/login', methods=['POST', 'OPTIONS'])
@cross_origin()
def monitor_login():
    """Monitor login with email and password"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        email = data.get('email', '').strip()
        password = data.get('password', '')
        
        if not email or not password:
            return jsonify({
                'success': False, 
                'message': 'Email and password required'
            }), 400
        
        result = db.session.execute(
            text("""
                SELECT Monitor_ID, Full_Name, Email, Phone,
                       Department, Office_Location, Is_Active
                FROM Monitors 
                WHERE Email = :email AND Password_Hash = :pwd AND Is_Active = 1
            """),
            {'email': email, 'pwd': password}
        )
        monitor = result.fetchone()
        
        if not monitor:
            return jsonify({
                'success': False, 
                'message': 'Invalid email or password'
            }), 401
        
        token = generate_token(monitor[0], 'monitor', 'monitor')
        
        return jsonify({
            'success': True,
            'message': 'Monitor login successful',
            'token': token,
            'monitor': {
                'monitor_id': monitor[0],
                'full_name': monitor[1],
                'email': monitor[2],
                'contact_no': monitor[3],
                'department': monitor[4],
                'office_location': monitor[5]
            }
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Monitor Login Error] {traceback.format_exc()}")
        return jsonify({
            'success': False, 
            'message': f'Server error: {str(e)}'
        }), 500


# ==================== MONITOR DECORATOR ====================

def monitor_required(f):
    """Decorator to verify monitor role"""
    @wraps(f)
    def decorated(current_user, *args, **kwargs):
        if current_user['role'] != 'monitor':
            return jsonify({'success': False, 'message': 'Monitor privileges required'}), 403
        return f(current_user, *args, **kwargs)
    return decorated


# ==================== MONITOR: GET ALL STUDENTS ====================

@login_bp.route('/monitor/students', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@monitor_required
def monitor_get_students(current_user):
    """Get all students for monitor dashboard"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    s.Student_Arid_No,
                    s.First_Name,
                    s.Last_Name,
                    s.Email,
                    s.Gender,
                    s.DOB,
                    s.Department,
                    s.Admission_Session,
                    s.Current_Semester,
                    s.CGPA,
                    s.Advisor_ID,
                    s.Created_At,
                    s.Family_Income,
                    s.Living_Arrangement,
                    s.Mother_Status,
                    s.Father_Status,
                    s.Brother_Count,
                    s.Sister_Count,
                    s.Birth_Order,
                    s.Guardian_Income_Range,
                    s.Relationship_Status
                FROM Students s
                ORDER BY s.Created_At DESC
            """)
        )
        
        columns = result.keys()
        students = [dict(zip(columns, row)) for row in result.fetchall()]
        
        for student in students:
            if student.get('Advisor_ID'):
                advisor_result = db.session.execute(
                    text("SELECT Full_Name FROM Advisors WHERE Advisor_ID = :aid"),
                    {'aid': student['Advisor_ID']}
                ).fetchone()
                student['Advisor_Name'] = advisor_result[0] if advisor_result else 'Not Assigned'
            else:
                student['Advisor_Name'] = 'Not Assigned'
            
            student['Is_Profile_Complete'] = student.get('DOB') is not None and student.get('Family_Income') is not None
        
        return jsonify({
            'success': True,
            'count': len(students),
            'students': students
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Monitor Get Students Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== MONITOR: ADD STUDENT ====================

@login_bp.route('/monitor/students', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@monitor_required
def monitor_add_student(current_user):
    """Add new student - Monitor can add with basic required fields"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        required_fields = ['Student_Arid_No', 'First_Name', 'Last_Name', 'Email', 'Password']
        for field in required_fields:
            if field not in data or not data[field]:
                return jsonify({'success': False, 'message': f'{field} is required'}), 400
        
        # Check if student already exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': data['Student_Arid_No']}
        ).fetchone()
        
        if existing:
            return jsonify({'success': False, 'message': 'Student with this ARID already exists'}), 409
        
        # Check if email already exists
        existing_email = db.session.execute(
            text("SELECT 1 FROM Students WHERE Email = :email"),
            {'email': data['Email']}
        ).fetchone()
        
        if existing_email:
            return jsonify({'success': False, 'message': 'Student with this email already exists'}), 409
        
        # Hash password
        password_hash = generate_password_hash(data['Password'])
        
        # Insert student matching your exact schema
        db.session.execute(text("""
            INSERT INTO Students (
                Student_Arid_No, First_Name, Last_Name, Email, Password_Hash,
                Department, Admission_Session, Current_Semester, CGPA, Gender,
                Advisor_ID, DOB, Family_Income, Living_Arrangement, 
                Mother_Status, Father_Status, Brother_Count, Sister_Count,
                Birth_Order, Guardian_Income_Range, Relationship_Status,
                Created_At
            ) VALUES (
                :arid, :first_name, :last_name, :email, :password_hash,
                :department, :admission_session, :current_semester, :cgpa, :gender,
                :advisor_id, :dob, :family_income, :living_arrangement,
                :mother_status, :father_status, :brother_count, :sister_count,
                :birth_order, :guardian_income, :relationship_status,
                GETDATE()
            )
        """), {
            'arid': data['Student_Arid_No'],
            'first_name': data['First_Name'],
            'last_name': data['Last_Name'],
            'email': data['Email'],
            'password_hash': password_hash,
            'department': data.get('Department'),
            'admission_session': data.get('Admission_Session'),
            'current_semester': data.get('Current_Semester'),
            'cgpa': data.get('CGPA'),
            'gender': data.get('Gender'),
            'advisor_id': data.get('Advisor_ID'),
            'dob': data.get('DOB'),
            'family_income': data.get('Family_Income'),
            'living_arrangement': data.get('Living_Arrangement'),
            'mother_status': data.get('Mother_Status'),
            'father_status': data.get('Father_Status'),
            'brother_count': data.get('Brother_Count'),
            'sister_count': data.get('Sister_Count'),
            'birth_order': data.get('Birth_Order'),
            'guardian_income': data.get('Guardian_Income_Range'),
            'relationship_status': data.get('Relationship_Status')
        })
        
        db.session.commit()
        
        return jsonify({
            'success': True, 
            'message': 'Student added successfully',
            'student_arid_no': data['Student_Arid_No']
        }), 201
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Monitor Add Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== MONITOR: UPDATE STUDENT ====================

@login_bp.route('/monitor/students/<arid_no>', methods=['PUT', 'OPTIONS'])
@cross_origin()
@token_required
@monitor_required
def monitor_update_student(current_user, arid_no):
    """Update existing student"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        # Check if student exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        # Build dynamic update query
        update_fields = []
        params = {'arid': arid_no}
        
        field_mapping = {
            'First_Name': 'First_Name',
            'Last_Name': 'Last_Name',
            'Email': 'Email',
            'Department': 'Department',
            'Admission_Session': 'Admission_Session',
            'Current_Semester': 'Current_Semester',
            'CGPA': 'CGPA',
            'Gender': 'Gender',
            'Advisor_ID': 'Advisor_ID',
            'DOB': 'DOB',
            'Family_Income': 'Family_Income',
            'Living_Arrangement': 'Living_Arrangement',
            'Mother_Status': 'Mother_Status',
            'Father_Status': 'Father_Status',
            'Brother_Count': 'Brother_Count',
            'Sister_Count': 'Sister_Count',
            'Birth_Order': 'Birth_Order',
            'Guardian_Income_Range': 'Guardian_Income_Range',
            'Relationship_Status': 'Relationship_Status'
        }
        
        for key, db_field in field_mapping.items():
            if key in data and data[key] is not None:
                update_fields.append(f"{db_field} = :{key.lower().replace(' ', '_')}")
                params[key.lower().replace(' ', '_')] = data[key]
        
        # Handle password update separately
        if 'Password' in data and data['Password']:
            update_fields.append("Password_Hash = :password_hash")
            params['password_hash'] = generate_password_hash(data['Password'])
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"UPDATE Students SET {', '.join(update_fields)} WHERE Student_Arid_No = :arid"
        db.session.execute(text(query), params)
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Student updated successfully'
        }), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Monitor Update Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== MONITOR: DELETE STUDENT ====================

@login_bp.route('/monitor/students/<arid_no>', methods=['DELETE', 'OPTIONS'])
@cross_origin()
@token_required
@monitor_required
def monitor_delete_student(current_user, arid_no):
    """Delete student and all associated data"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        # Check if student exists
        existing = db.session.execute(
            text("SELECT 1 FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        # Delete related records first (same tables as admin uses)
        related_tables = [
            'Daily_Checkins',
            'Weekly_Checkins',
            'Student_Active_Remedies',
            'Student_Responses',
            'Diagnosis_Results',
            'Student_Sessions',
            'Student_Alerts',
            'Notifications',
            'External_Referral_History',
            'Advisor_Referrals',
            'Advisor_Appointments'
        ]
        
        for table in related_tables:
            try:
                db.session.execute(
                    text(f"DELETE FROM {table} WHERE Student_Arid_No = :arid"),
                    {'arid': arid_no}
                )
            except Exception as table_error:
                print(f"Warning: Could not delete from {table}: {table_error}")
        
        # Finally delete student
        db.session.execute(
            text("DELETE FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Student {arid_no} deleted successfully'
        }), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Monitor Delete Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== MONITOR: DASHBOARD STATS ====================

@login_bp.route('/monitor/dashboard-stats', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@monitor_required
def monitor_dashboard_stats(current_user):
    """Get dashboard statistics for monitor"""
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        stats = {}
        
        result = db.session.execute(text("SELECT COUNT(*) FROM Students"))
        stats['total_students'] = result.fetchone()[0]
        
        result = db.session.execute(
            text("""
                SELECT Department, COUNT(*) as count 
                FROM Students 
                WHERE Department IS NOT NULL 
                GROUP BY Department
            """)
        )
        stats['students_by_department'] = [dict(zip(result.keys(), row)) for row in result.fetchall()]
        
        result = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Students 
                WHERE Created_At >= DATEADD(day, -7, GETDATE())
            """)
        )
        stats['recent_students'] = result.fetchone()[0]
        
        result = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Students 
                WHERE DOB IS NOT NULL AND Family_Income IS NOT NULL
            """)
        )
        stats['completed_profiles'] = result.fetchone()[0]
        
        stats['incomplete_profiles'] = stats['total_students'] - stats['completed_profiles']
        
        return jsonify({
            'success': True,
            'stats': stats
        }), 200
        
    except Exception as e:
        import traceback
        print(f"[Monitor Dashboard Stats Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500