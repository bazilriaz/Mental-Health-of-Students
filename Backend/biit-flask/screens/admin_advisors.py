from flask import Blueprint, request, jsonify
from flask_cors import cross_origin
from sqlalchemy import text
from config import db
from datetime import datetime
from werkzeug.security import generate_password_hash
import os

admin_advisors_bp = Blueprint('admin_advisors', __name__)

# Import JWT secret from login.py or define here
JWT_SECRET = os.environ.get('JWT_SECRET', 'your-secret-key-change-in-production')

# Import the token_required decorator from login module
from screens.login import token_required, admin_required


# ==================== GET ALL ADVISORS ====================
@admin_advisors_bp.route('/admin/advisors', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_advisors(current_user):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        result = db.session.execute(
            text("""
                SELECT Advisor_ID, Full_Name, Email, Phone, Department, 
                       Specialization, Office_Location, Available_Hours, 
                       Is_Active, Created_At
                FROM Advisors
                ORDER BY Full_Name
            """)
        )
        
        columns = result.keys()
        advisors = [dict(zip(columns, row)) for row in result.fetchall()]
        
        for advisor in advisors:
            advisor['Is_Active'] = bool(advisor['Is_Active']) if advisor['Is_Active'] is not None else True
            advisor['Created_At'] = advisor['Created_At'].isoformat() if advisor['Created_At'] else None
            
            # Get assigned students
            students_result = db.session.execute(
                text("""
                    SELECT Student_Arid_No, First_Name, Last_Name, Email,
                           Department, Current_Semester, CGPA, Gender
                    FROM Students
                    WHERE Advisor_ID = :aid
                """),
                {'aid': advisor['Advisor_ID']}
            )
            
            s_columns = students_result.keys()
            advisor['assigned_students'] = [dict(zip(s_columns, row)) for row in students_result.fetchall()]
            
            # Get pending referrals
            referrals_result = db.session.execute(
                text("""
                    SELECT r.Referral_ID, r.Student_Arid_No,
                           s.First_Name + ' ' + s.Last_Name as Student_Name,
                           r.Issue_Category, r.Referral_Date, r.Status
                    FROM Referrals r
                    JOIN Students s ON r.Student_Arid_No = s.Student_Arid_No
                    WHERE r.Advisor_ID = :aid AND r.Status = 'Pending'
                """),
                {'aid': advisor['Advisor_ID']}
            )
            
            r_columns = referrals_result.keys()
            advisor['pending_referrals'] = [dict(zip(r_columns, row)) for row in referrals_result.fetchall()]
        
        return jsonify({'success': True, 'advisors': advisors}), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Advisors Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== CREATE NEW ADVISOR ====================
@admin_advisors_bp.route('/admin/advisors', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def create_advisor(current_user):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        required = ['Full_Name', 'Email', 'Password']
        for field in required:
            if not data.get(field):
                return jsonify({'success': False, 'message': f'{field} is required'}), 400
        
        password_hash = generate_password_hash(data['Password'])
        
        # Check if email exists
        existing = db.session.execute(
            text("SELECT Advisor_ID FROM Advisors WHERE Email = :email"),
            {'email': data['Email']}
        ).fetchone()
        
        if existing:
            return jsonify({'success': False, 'message': 'Email already exists'}), 409
        
        db.session.execute(
            text("""
                INSERT INTO Advisors (Full_Name, Email, Phone, Department,
                                    Specialization, Office_Location, Available_Hours,
                                    Is_Active, Password_Hash, Created_At)
                VALUES (:name, :email, :phone, :dept, :spec, :office, :hours, :active, :pwd, GETDATE())
            """),
            {
                'name': data['Full_Name'],
                'email': data['Email'],
                'phone': data.get('Phone', ''),
                'dept': data.get('Department', ''),
                'spec': data.get('Specialization', ''),
                'office': data.get('Office_Location', ''),
                'hours': data.get('Available_Hours', ''),
                'active': data.get('Is_Active', True),
                'pwd': password_hash
            }
        )
        
        db.session.commit()
        
        result = db.session.execute(text("SELECT @@IDENTITY as Advisor_ID"))
        advisor_id = result.fetchone()[0]
        
        return jsonify({
            'success': True,
            'message': 'Advisor created successfully',
            'advisor_id': int(advisor_id),
            'advisor_name': data['Full_Name']
        }), 201
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Create Advisor Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== UPDATE ADVISOR ====================
@admin_advisors_bp.route('/admin/advisors/<int:advisor_id>', methods=['PUT', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def update_advisor(current_user, advisor_id):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        
        # Check if advisor exists
        existing = db.session.execute(
            text("SELECT Advisor_ID FROM Advisors WHERE Advisor_ID = :aid"),
            {'aid': advisor_id}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Advisor not found'}), 404
        
        # Build dynamic update
        update_fields = []
        params = {'aid': advisor_id}
        
        field_map = {
            'Full_Name': 'Full_Name',
            'Email': 'Email',
            'Phone': 'Phone',
            'Department': 'Department',
            'Specialization': 'Specialization',
            'Office_Location': 'Office_Location',
            'Available_Hours': 'Available_Hours',
            'Is_Active': 'Is_Active'
        }
        
        for key, col in field_map.items():
            if key in data:
                update_fields.append(f"{col} = :{key.lower()}")
                params[key.lower()] = data[key]
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"UPDATE Advisors SET {', '.join(update_fields)} WHERE Advisor_ID = :aid"
        db.session.execute(text(query), params)
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'Advisor updated successfully'}), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Update Advisor Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== DELETE ADVISOR ====================
@admin_advisors_bp.route('/admin/advisors/<int:advisor_id>', methods=['DELETE', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def delete_advisor(current_user, advisor_id):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        existing = db.session.execute(
            text("SELECT Advisor_ID FROM Advisors WHERE Advisor_ID = :aid"),
            {'aid': advisor_id}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Advisor not found'}), 404
        
        # Unassign students first
        db.session.execute(
            text("UPDATE Students SET Advisor_ID = NULL WHERE Advisor_ID = :aid"),
            {'aid': advisor_id}
        )
        
        db.session.execute(
            text("DELETE FROM Advisors WHERE Advisor_ID = :aid"),
            {'aid': advisor_id}
        )
        
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'Advisor deleted successfully'}), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Delete Advisor Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== GET UNASSIGNED STUDENTS ====================
@admin_advisors_bp.route('/admin/students', methods=['GET', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def get_students(current_user):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        unassigned = request.args.get('unassigned', 'false').lower() == 'true'
        
        if unassigned:
            result = db.session.execute(
                text("""
                    SELECT Student_Arid_No, First_Name, Last_Name, Email,
                           Department, Current_Semester, CGPA, Gender
                    FROM Students
                    WHERE Advisor_ID IS NULL
                    ORDER BY First_Name
                """)
            )
        else:
            result = db.session.execute(
                text("""
                    SELECT Student_Arid_No, First_Name, Last_Name, Email,
                           Department, Current_Semester, CGPA, Gender, Advisor_ID
                    FROM Students
                    ORDER BY First_Name
                """)
            )
        
        columns = result.keys()
        students = []
        for row in result.fetchall():
            student = dict(zip(columns, row))
            if 'CGPA' in student and student['CGPA']:
                student['CGPA'] = float(student['CGPA'])
            students.append(student)
        
        return jsonify({'success': True, 'students': students}), 200
        
    except Exception as e:
        import traceback
        print(f"[Get Students Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== ASSIGN STUDENT TO ADVISOR ====================
@admin_advisors_bp.route('/admin/assign-student', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def assign_student(current_user):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        advisor_id = data.get('advisor_id')
        student_arid = data.get('student_arid_no')
        
        if not advisor_id or not student_arid:
            return jsonify({'success': False, 'message': 'advisor_id and student_arid_no required'}), 400
        
        # Check advisor
        advisor = db.session.execute(
            text("SELECT Advisor_ID FROM Advisors WHERE Advisor_ID = :aid AND Is_Active = 1"),
            {'aid': advisor_id}
        ).fetchone()
        
        if not advisor:
            return jsonify({'success': False, 'message': 'Advisor not found or inactive'}), 404
        
        # Check student
        student = db.session.execute(
            text("SELECT Student_Arid_No FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': student_arid}
        ).fetchone()
        
        if not student:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        db.session.execute(
            text("UPDATE Students SET Advisor_ID = :aid WHERE Student_Arid_No = :arid"),
            {'aid': advisor_id, 'arid': student_arid}
        )
        
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'Student assigned successfully'}), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Assign Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== UNASSIGN STUDENT FROM ADVISOR ====================
@admin_advisors_bp.route('/admin/unassign-student', methods=['POST', 'OPTIONS'])
@cross_origin()
@token_required
@admin_required
def unassign_student(current_user):
    if request.method == 'OPTIONS':
        return jsonify({'success': True}), 200
        
    try:
        data = request.get_json()
        student_arid = data.get('student_arid_no')
        
        if not student_arid:
            return jsonify({'success': False, 'message': 'student_arid_no required'}), 400
        
        student = db.session.execute(
            text("SELECT Student_Arid_No FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': student_arid}
        ).fetchone()
        
        if not student:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        db.session.execute(
            text("UPDATE Students SET Advisor_ID = NULL WHERE Student_Arid_No = :arid"),
            {'arid': student_arid}
        )
        
        db.session.commit()
        
        return jsonify({'success': True, 'message': 'Student unassigned successfully'}), 200
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Unassign Student Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500