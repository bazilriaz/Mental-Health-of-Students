from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
import json
from datetime import datetime

profile_bp = Blueprint('profile', __name__)


def calculate_age(dob):
    """Calculate age from DOB string or date object"""
    if dob is None:
        return None
    if isinstance(dob, str):
        dob = datetime.strptime(dob, '%Y-%m-%d').date()
    today = datetime.now().date()
    age = today.year - dob.year
    if (today.month, today.day) < (dob.month, dob.day):
        age -= 1
    return age


@profile_bp.route('/profile/questions', methods=['GET'])
def get_profile_questions():
    """Fetch dynamic profile questions from Profile_Question_Bank"""
    try:
        result = db.session.execute(
            text("""
                SELECT PQ_ID, Question_Text, Input_Type, Target_Column, 
                       Options_JSON, Is_Mandatory, Display_Order
                FROM Profile_Question_Bank
                ORDER BY Display_Order ASC
            """)
        )
        
        questions = []
        for row in result:
            # Parse Options_JSON if it exists
            options = []
            if row[4] and row[4] != 'NULL':  # Options_JSON
                try:
                    options = json.loads(row[4])
                except:
                    options = []
            
            questions.append({
                'id': row[0],
                'text': row[1],
                'input_type': row[2],
                'target_column': row[3],
                'options': options,
                'is_mandatory': row[5] if row[5] is not None else 1,
                'display_order': row[6] if row[6] is not None else 0
            })
        
        return jsonify({
            'success': True,
            'count': len(questions),
            'questions': questions
        })
        
    except Exception as e:
        import traceback
        return jsonify({'success': False, 'message': str(e)}), 500


@profile_bp.route('/profile/submit', methods=['POST'])
def submit_profile():
    """Save profile answers to Students table"""
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        answers = data.get('answers', {})
        
        if not arid_no:
            return jsonify({'success': False, 'message': 'ARID required'}), 400
        
        if not answers:
            return jsonify({'success': False, 'message': 'No answers provided'}), 400
        
        # Build dynamic UPDATE query
        set_clauses = []
        params = {'arid': arid_no}
        
        for column, value in answers.items():
            # Sanitize column name
            safe_column = ''.join(c for c in column if c.isalnum() or c == '_')
            if safe_column:
                set_clauses.append(f"{safe_column} = :{safe_column}")
                params[safe_column] = value
        
        if not set_clauses:
            return jsonify({'success': False, 'message': 'No valid answers'}), 400
        
        query = f"""
            UPDATE Students 
            SET {', '.join(set_clauses)}
            WHERE Student_Arid_No = :arid
        """
        
        db.session.execute(text(query), params)
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Profile saved successfully'
        })
        
    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


@profile_bp.route('/profile/check/<arid_no>', methods=['GET'])
def check_profile_complete(arid_no):
    """
    Check if profile is complete based on required fields:
    - DOB (already filled in Students table)
    - Guardian_Income_Range
    - Hostel_Status
    """
    try:
        result = db.session.execute(
            text("""
                SELECT DOB, Guardian_Income_Range, Hostel_Status,
                       First_Name, Last_Name, Gender, Department, Current_Semester
                FROM Students
                WHERE Student_Arid_No = :arid
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'Student not found'}), 404
        
        dob = result[0]
        income = result[1]
        hostel = result[2]
        
        # Profile is complete if DOB + required fields are filled
        is_complete = (
            dob is not None and 
            income is not None and 
            hostel is not None
        )
        
        return jsonify({
            'success': True,
            'is_profile_complete': is_complete,
            'student_data': {
                'arid_no': arid_no,
                'first_name': result[3],
                'last_name': result[4],
                'gender': result[5],
                'department': result[6],
                'semester': result[7]
            }
        })
        
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500