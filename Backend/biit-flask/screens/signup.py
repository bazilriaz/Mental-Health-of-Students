from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
from datetime import datetime
import re

signup_bp = Blueprint('signup', __name__)

# Validation patterns
ARID_PATTERN = re.compile(r'^\d{4}-ARID-\d{4}$', re.IGNORECASE)
EMAIL_PATTERN = re.compile(r'^[a-zA-Z0-9._%+-]+@biit\.edu\.pk$')

@signup_bp.route('/signup', methods=['POST'])
def signup():
    try:
        data = request.get_json()
        
        # Required fields validation
        required_fields = [
            'arid_no', 'first_name', 'last_name', 'email', 
            'password', 'department', 'admission_session', 
            'current_semester', 'gender'
        ]
        
        missing_fields = [f for f in required_fields if not data.get(f)]
        if missing_fields:
            return jsonify({
                'success': False, 
                'message': f'Missing required fields: {", ".join(missing_fields)}'
            }), 400
        
        # Extract and validate data
        arid_no = data.get('arid_no').strip().upper()
        first_name = data.get('first_name').strip()
        last_name = data.get('last_name').strip()
        email = data.get('email').strip().lower()
        password = data.get('password')
        department = data.get('department')
        admission_session = data.get('admission_session')
        current_semester = data.get('current_semester')
        gender = data.get('gender')
        
        # Validate ARID format (e.g., 2022-ARID-1234)
        if not ARID_PATTERN.match(arid_no):
            return jsonify({
                'success': False,
                'message': 'Invalid ARID format. Use format: YYYY-ARID-XXXX (e.g., 2022-ARID-1234)'
            }), 400
        
        # Validate email domain
        if not EMAIL_PATTERN.match(email):
            return jsonify({
                'success': False,
                'message': 'Invalid email. Must use @biit.edu.pk domain'
            }), 400
        
        # Validate password length
        if len(password) < 6:
            return jsonify({
                'success': False,
                'message': 'Password must be at least 6 characters long'
            }), 400
        
        # Check if ARID already exists
        existing_arid = db.session.execute(
            text("SELECT Student_Arid_No FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if existing_arid:
            return jsonify({
                'success': False,
                'message': 'This ARID number is already registered'
            }), 409
        
        # Check if email already exists
        existing_email = db.session.execute(
            text("SELECT Email FROM Students WHERE Email = :email"),
            {'email': email}
        ).fetchone()
        
        if existing_email:
            return jsonify({
                'success': False,
                'message': 'This email is already registered'
            }), 409
        
        # Set default advisor based on department (you can customize this logic)
        advisor_mapping = {
            'BSCS': 1,
            'BSIT': 2,
            'BSSE': 3,
            'BSAI': 4  # Add more as needed
        }
        advisor_id = advisor_mapping.get(department.upper(), 1)
        
        # Insert new student
        db.session.execute(
            text("""
                INSERT INTO Students (
                    Student_Arid_No, First_Name, Last_Name, Email, 
                    Password_Hash, Department, Admission_Session, 
                    Current_Semester, Gender, Advisor_ID, Created_At
                ) VALUES (
                    :arid, :first_name, :last_name, :email,
                    :password, :department, :admission_session,
                    :semester, :gender, :advisor_id, :created_at
                )
            """),
            {
                'arid': arid_no,
                'first_name': first_name,
                'last_name': last_name,
                'email': email,
                'password': password,  # In production, hash this!
                'department': department,
                'admission_session': admission_session,
                'semester': current_semester,
                'gender': gender,
                'advisor_id': advisor_id,
                'created_at': datetime.utcnow()
            }
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Account created successfully! Please login.',
            'student': {
                'arid_no': arid_no,
                'first_name': first_name,
                'last_name': last_name,
                'email': email
            }
        }), 201
        
    except Exception as e:
        import traceback
        print(f"[Signup Error] {traceback.format_exc()}")
        db.session.rollback()
        return jsonify({
            'success': False,
            'message': f'Server error: {str(e)}'
        }), 500


# Get available departments and sessions for dropdown
@signup_bp.route('/signup/metadata', methods=['GET'])
def get_signup_metadata():
    """Get dropdown options for signup form"""
    try:
        departments = ['BSCS', 'BSIT', 'BSSE', 'BSAI', 'BSDS']  # Add your departments
        sessions = ['Spring-2020', 'Fall-2020', 'Spring-2021', 'Fall-2021', 
                   'Spring-2022', 'Fall-2022', 'Spring-2023', 'Fall-2023',
                   'Spring-2024', 'Fall-2024']
        genders = ['Male', 'Female', 'Other']
        
        return jsonify({
            'success': True,
            'departments': departments,
            'admission_sessions': sessions,
            'genders': genders
        })
        
    except Exception as e:
        return jsonify({
            'success': False,
            'message': str(e)
        }), 500