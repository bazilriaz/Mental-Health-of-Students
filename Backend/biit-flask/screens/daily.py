from flask import Blueprint, jsonify, request
from config import db
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError
import json
from datetime import datetime


daily_questions_bp = Blueprint('daily_questions', __name__)

# ============================================
# GET ALL DAILY QUESTIONS
# ============================================
@daily_questions_bp.route('/daily-questions', methods=['GET'])
def get_daily_questions():
    """Get all questions from Daily_Question_Bank ordered by Display_Order"""
    try:
        result = db.session.execute(text("""
            SELECT 
                D_Question_ID,
                Question_Text,
                Input_Type,
                Target_Column,
                Options_JSON,
                Display_Order,
                Parent_Question_ID,
                Show_When_Value,
                Created_By,
                Created_By_ID,
                Updated_At,
                Is_Active
            FROM Daily_Question_Bank
            ORDER BY Display_Order ASC, D_Question_ID ASC
        """))

        questions = []
        for row in result:
            options = {}
            if row[4]:
                try:
                    options = json.loads(row[4])
                except:
                    options = {}

            questions.append({
                'D_Question_ID': row[0],
                'Question_Text': row[1],
                'Input_Type': row[2],
                'Target_Column': row[3],
                'Options_JSON': options,
                'Display_Order': row[5],
                'Parent_Question_ID': row[6],
                'Show_When_Value': row[7],
                'Created_By': row[8],
                'Created_By_ID': row[9],
                'Updated_At': row[10].isoformat() if row[10] else None,
                'Is_Active': bool(row[11]) if row[11] is not None else True
            })

        return jsonify({
            'success': True,
            'questions': questions,
            'count': len(questions)
        })

    except Exception as e:
        import traceback
        print(f"[Daily Questions ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# GET SINGLE QUESTION BY ID
# ============================================
@daily_questions_bp.route('/daily-questions/<int:question_id>', methods=['GET'])
def get_question_by_id(question_id):
    """Get a specific question by ID"""
    try:
        result = db.session.execute(text("""
            SELECT 
                D_Question_ID,
                Question_Text,
                Input_Type,
                Target_Column,
                Options_JSON,
                Display_Order,
                Parent_Question_ID,
                Show_When_Value,
                Created_By,
                Created_By_ID,
                Updated_At,
                Is_Active
            FROM Daily_Question_Bank
            WHERE D_Question_ID = :id
        """), {'id': question_id}).fetchone()

        if not result:
            return jsonify({
                'success': False,
                'message': f'Question with ID {question_id} not found'
            }), 404

        options = {}
        if result[4]:
            try:
                options = json.loads(result[4])
            except:
                options = {}

        return jsonify({
            'success': True,
            'question': {
                'D_Question_ID': result[0],
                'Question_Text': result[1],
                'Input_Type': result[2],
                'Target_Column': result[3],
                'Options_JSON': options,
                'Display_Order': result[5],
                'Parent_Question_ID': result[6],
                'Show_When_Value': result[7],
                'Created_By': result[8],
                'Created_By_ID': result[9],
                'Updated_At': result[10].isoformat() if result[10] else None,
                'Is_Active': bool(result[11]) if result[11] is not None else True
            }
        })

    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# CREATE NEW DAILY QUESTION
# ============================================
@daily_questions_bp.route('/daily-questions/create', methods=['POST'])
def create_daily_question():
    """Create a new daily question - Accessible by Advisor, Admin, Professional"""
    try:
        data = request.get_json()

        # Required fields
        question_text = data.get('question_text')
        input_type = data.get('input_type')
        target_column = data.get('target_column')
        created_by = data.get('created_by')
        created_by_id = data.get('created_by_id')

        if not question_text or not input_type or not target_column:
            return jsonify({
                'success': False,
                'message': 'Question_Text, Input_Type, and Target_Column are required'
            }), 400

        if not created_by or not created_by_id:
            return jsonify({
                'success': False,
                'message': 'Created_By and Created_By_ID are required'
            }), 400

        # Optional fields
        options_json = data.get('options_json', {})
        display_order = data.get('display_order', 0)
        parent_question_id = data.get('parent_question_id')
        show_when_value = data.get('show_when_value')
        is_active = data.get('is_active', True)

        # Validate input_type
        valid_types = ['slider', 'dropdown', 'text', 'number', 'date', 'checkbox', 'radio', 'yes_no']
        if input_type not in valid_types:
            return jsonify({
                'success': False,
                'message': f'Invalid Input_Type. Must be one of: {valid_types}'
            }), 400

        # Validate created_by
        valid_roles = ['advisor', 'admin', 'professional']
        if created_by not in valid_roles:
            return jsonify({
                'success': False,
                'message': f'Invalid Created_By. Must be one of: {valid_roles}'
            }), 400

        # Convert options to JSON string
        options_str = json.dumps(options_json) if options_json else None

        # Insert with OUTPUT to get the new ID
        result = db.session.execute(text("""
            INSERT INTO Daily_Question_Bank 
            (Question_Text, Input_Type, Target_Column, Options_JSON, 
             Display_Order, Parent_Question_ID, Show_When_Value,
             Created_By, Created_By_ID, Is_Active, Updated_At)
            OUTPUT INSERTED.D_Question_ID
            VALUES (:question_text, :input_type, :target_column, :options_json,
                    :display_order, :parent_question_id, :show_when_value,
                    :created_by, :created_by_id, :is_active, GETDATE())
        """), {
            'question_text': question_text,
            'input_type': input_type,
            'target_column': target_column,
            'options_json': options_str,
            'display_order': display_order,
            'parent_question_id': parent_question_id,
            'show_when_value': show_when_value,
            'created_by': created_by,
            'created_by_id': created_by_id,
            'is_active': 1 if is_active else 0
        })

        new_id = result.fetchone()[0]
        db.session.commit()

        return jsonify({
            'success': True,
            'message': 'Daily question created successfully',
            'D_Question_ID': new_id,
            'question': {
                'D_Question_ID': new_id,
                'Question_Text': question_text,
                'Input_Type': input_type,
                'Target_Column': target_column,
                'Display_Order': display_order,
                'Created_By': created_by,
                'Is_Active': is_active
            }
        }), 201

    except IntegrityError as ie:
        db.session.rollback()
        return jsonify({
            'success': False,
            'message': 'Database integrity error. Check for duplicate display order or invalid references.',
            'error': str(ie)
        }), 409
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Create Daily Question ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# UPDATE DAILY QUESTION
# ============================================
@daily_questions_bp.route('/daily-questions/<int:question_id>', methods=['PUT'])
def update_daily_question(question_id):
    """Update an existing daily question"""
    try:
        data = request.get_json()

        # Check if question exists
        check = db.session.execute(text("""
            SELECT D_Question_ID FROM Daily_Question_Bank WHERE D_Question_ID = :id
        """), {'id': question_id}).fetchone()

        if not check:
            return jsonify({
                'success': False,
                'message': f'Question with ID {question_id} not found'
            }), 404

        # Build dynamic update query
        updates = []
        params = {'id': question_id}

        if 'question_text' in data:
            updates.append("Question_Text = :question_text")
            params['question_text'] = data['question_text']

        if 'input_type' in data:
            updates.append("Input_Type = :input_type")
            params['input_type'] = data['input_type']

        if 'target_column' in data:
            updates.append("Target_Column = :target_column")
            params['target_column'] = data['target_column']

        if 'options_json' in data:
            updates.append("Options_JSON = :options_json")
            params['options_json'] = json.dumps(data['options_json'])

        if 'display_order' in data:
            updates.append("Display_Order = :display_order")
            params['display_order'] = data['display_order']

        if 'parent_question_id' in data:
            updates.append("Parent_Question_ID = :parent_question_id")
            params['parent_question_id'] = data['parent_question_id']

        if 'show_when_value' in data:
            updates.append("Show_When_Value = :show_when_value")
            params['show_when_value'] = data['show_when_value']

        if 'is_active' in data:
            updates.append("Is_Active = :is_active")
            params['is_active'] = 1 if data['is_active'] else 0

        if not updates:
            return jsonify({
                'success': False,
                'message': 'No fields to update'
            }), 400

        updates.append("Updated_At = GETDATE()")

        query = f"UPDATE Daily_Question_Bank SET {', '.join(updates)} WHERE D_Question_ID = :id"

        db.session.execute(text(query), params)
        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'Question {question_id} updated successfully'
        })

    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Update Daily Question ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# DELETE DAILY QUESTION (Soft Delete)
# ============================================
@daily_questions_bp.route('/daily-questions/<int:question_id>', methods=['DELETE'])
def delete_daily_question(question_id):
    """Soft delete a daily question by setting Is_Active = 0"""
    try:
        check = db.session.execute(text("""
            SELECT D_Question_ID FROM Daily_Question_Bank WHERE D_Question_ID = :id
        """), {'id': question_id}).fetchone()

        if not check:
            return jsonify({
                'success': False,
                'message': f'Question with ID {question_id} not found'
            }), 404

        db.session.execute(text("""
            UPDATE Daily_Question_Bank 
            SET Is_Active = 0, Updated_At = GETDATE()
            WHERE D_Question_ID = :id
        """), {'id': question_id})

        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'Question {question_id} deactivated successfully'
        })

    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# HARD DELETE DAILY QUESTION (Admin Only)
# ============================================
@daily_questions_bp.route('/daily-questions/<int:question_id>/hard-delete', methods=['DELETE'])
def hard_delete_daily_question(question_id):
    """Permanently delete a daily question - USE WITH CAUTION"""
    try:
        check = db.session.execute(text("""
            SELECT D_Question_ID FROM Daily_Question_Bank WHERE D_Question_ID = :id
        """), {'id': question_id}).fetchone()

        if not check:
            return jsonify({
                'success': False,
                'message': f'Question with ID {question_id} not found'
            }), 404

        db.session.execute(text("""
            DELETE FROM Daily_Question_Bank WHERE D_Question_ID = :id
        """), {'id': question_id})

        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'Question {question_id} permanently deleted'
        })

    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# REORDER QUESTIONS (Bulk Update)
# ============================================
@daily_questions_bp.route('/daily-questions/reorder', methods=['POST'])
def reorder_questions():
    """Bulk update display order for questions"""
    try:
        data = request.get_json()
        orders = data.get('orders', [])

        if not orders:
            return jsonify({
                'success': False,
                'message': 'No order data provided'
            }), 400

        for item in orders:
            db.session.execute(text("""
                UPDATE Daily_Question_Bank 
                SET Display_Order = :order, Updated_At = GETDATE()
                WHERE D_Question_ID = :id
            """), {
                'id': item['id'],
                'order': item['display_order']
            })

        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'Updated order for {len(orders)} questions'
        })

    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# GET QUESTIONS BY CREATOR ROLE
# ============================================
@daily_questions_bp.route('/daily-questions/by-role/<role>', methods=['GET'])
def get_questions_by_role(role):
    """Get questions created by a specific role (advisor/admin/professional)"""
    try:
        valid_roles = ['advisor', 'admin', 'professional']
        if role not in valid_roles:
            return jsonify({
                'success': False,
                'message': f'Invalid role. Must be one of: {valid_roles}'
            }), 400

        result = db.session.execute(text("""
            SELECT 
                D_Question_ID,
                Question_Text,
                Input_Type,
                Target_Column,
                Options_JSON,
                Display_Order,
                Parent_Question_ID,
                Show_When_Value,
                Created_By,
                Created_By_ID,
                Updated_At,
                Is_Active
            FROM Daily_Question_Bank
            WHERE Created_By = :role
            ORDER BY Display_Order ASC
        """), {'role': role})

        questions = []
        for row in result:
            options = {}
            if row[4]:
                try:
                    options = json.loads(row[4])
                except:
                    options = {}

            questions.append({
                'D_Question_ID': row[0],
                'Question_Text': row[1],
                'Input_Type': row[2],
                'Target_Column': row[3],
                'Options_JSON': options,
                'Display_Order': row[5],
                'Parent_Question_ID': row[6],
                'Show_When_Value': row[7],
                'Created_By': row[8],
                'Created_By_ID': row[9],
                'Updated_At': row[10].isoformat() if row[10] else None,
                'Is_Active': bool(row[11]) if row[11] is not None else True
            })

        return jsonify({
            'success': True,
            'role': role,
            'questions': questions,
            'count': len(questions)
        })

    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# TOGGLE QUESTION ACTIVE STATUS
# ============================================
@daily_questions_bp.route('/daily-questions/<int:question_id>/toggle', methods=['POST'])
def toggle_question_active(question_id):
    """Toggle the active status of a question"""
    try:
        result = db.session.execute(text("""
            SELECT Is_Active FROM Daily_Question_Bank WHERE D_Question_ID = :id
        """), {'id': question_id}).fetchone()

        if not result:
            return jsonify({
                'success': False,
                'message': f'Question with ID {question_id} not found'
            }), 404

        current_status = bool(result[0]) if result[0] is not None else True
        new_status = not current_status

        db.session.execute(text("""
            UPDATE Daily_Question_Bank 
            SET Is_Active = :status, Updated_At = GETDATE()
            WHERE D_Question_ID = :id
        """), {
            'id': question_id,
            'status': 1 if new_status else 0
        })

        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'Question {question_id} {"activated" if new_status else "deactivated"}',
            'is_active': new_status
        })

    except Exception as e:
        db.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# STUDENT DAILY ANSWERS API
# ============================================================================

# ============================================
# GET ACTIVE QUESTIONS FOR STUDENT
# ============================================
@daily_questions_bp.route('/daily-questions/student/<string:student_arid>', methods=['GET'])
def get_student_daily_questions(student_arid):
    """Get active questions for student's daily check-in, excluding already answered today"""
    try:
        today = datetime.now().strftime('%Y-%m-%d')

        result = db.session.execute(text("""
            SELECT 
                q.D_Question_ID,
                q.Question_Text,
                q.Input_Type,
                q.Target_Column,
                q.Options_JSON,
                q.Display_Order,
                q.Parent_Question_ID,
                q.Show_When_Value
            FROM Daily_Question_Bank q
            WHERE q.Is_Active = 1
            AND q.D_Question_ID NOT IN (
                SELECT D_Question_ID FROM Student_Daily_Answers 
                WHERE Student_ARID = :arid AND CAST(Answered_At AS DATE) = :today
            )
            ORDER BY q.Display_Order ASC
        """), {'arid': student_arid, 'today': today})

        questions = []
        for row in result:
            options = {}
            if row[4]:
                try:
                    options = json.loads(row[4])
                except:
                    options = {}

            questions.append({
                'D_Question_ID': row[0],
                'Question_Text': row[1],
                'Input_Type': row[2],
                'Target_Column': row[3],
                'Options_JSON': options,
                'Display_Order': row[5],
                'Parent_Question_ID': row[6],
                'Show_When_Value': row[7]
            })

        return jsonify({
            'success': True,
            'questions': questions,
            'count': len(questions),
            'date': today
        })

    except Exception as e:
        import traceback
        print(f"[Student Daily Questions ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================
# SUBMIT STUDENT ANSWERS (Dual Write)
# ============================================
@daily_questions_bp.route('/daily-answers/submit', methods=['POST'])
def submit_daily_answers():
    """Submit student daily answers - writes to BOTH Student_Daily_Answers AND Daily_Checkins"""
    try:
        data = request.get_json()
        student_arid = data.get('student_arid_no')
        answers = data.get('answers', [])

        if not student_arid or not answers:
            return jsonify({
                'success': False,
                'message': 'Student ARID and answers are required'
            }), 400

        # ============================================================
        # STEP 1: Insert all answers into Student_Daily_Answers
        # ============================================================
        inserted_count = 0
        checkin_data = {}

        for ans in answers:
            question_id = ans.get('question_id')
            answer_value = ans.get('answer_value')
            text_answer = ans.get('text_answer')

            if not question_id:
                continue

            q_result = db.session.execute(text("""
                SELECT Target_Column, Input_Type FROM Daily_Question_Bank 
                WHERE D_Question_ID = :qid
            """), {'qid': question_id}).fetchone()

            if not q_result:
                continue

            target_column = q_result[0]
            input_type = q_result[1]

            db.session.execute(text("""
                INSERT INTO Student_Daily_Answers 
                (Student_ARID, D_Question_ID, Answer_Value, Text_Answer, Target_Column, Input_Type, Answered_At)
                VALUES (:student_arid, :question_id, :answer_value, :text_answer, :target_column, :input_type, GETDATE())
            """), {
                'student_arid': student_arid,
                'question_id': question_id,
                'answer_value': str(answer_value) if answer_value is not None else None,
                'text_answer': text_answer if text_answer else None,
                'target_column': target_column,
                'input_type': input_type
            })
            inserted_count += 1

            checkin_data[target_column] = {
                'value': answer_value,
                'text': text_answer,
                'input_type': input_type
            }

        # ============================================================
        # STEP 2: Update/Insert into Daily_Checkins (mapped columns)
        # ============================================================
        _update_daily_checkins(student_arid, checkin_data)

        # Auto-update family status if loss reported
        _update_student_family_status(student_arid, checkin_data)

        db.session.commit()

        return jsonify({
            'success': True,
            'message': f'{inserted_count} answers submitted successfully',
            'submitted_count': inserted_count
        }), 201

    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Submit Daily Answers ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


def _update_daily_checkins(student_arid, checkin_data):
    """Map dynamic answers to Daily_Checkins columns and update/insert"""
    try:
        today = datetime.now().strftime('%Y-%m-%d')

        mood_score = _extract_numeric(checkin_data, 'Mood_Score')
        sleep_hours = _extract_numeric(checkin_data, 'Sleep_Hours')
        stress_level = _extract_numeric(checkin_data, 'Stress_Level')
        quiz_subject = _extract_text(checkin_data, 'Quiz_Subject')
        assignment_due_date = _extract_text(checkin_data, 'Assignment_Due_Date')
        note = _extract_text(checkin_data, 'Note')
        remedies_count = _extract_numeric(checkin_data, 'Remedies_Completed_Count')

        existing = db.session.execute(text("""
            SELECT Log_ID FROM Daily_Checkins 
            WHERE Student_Arid_No = :arid AND CAST(Checkin_Date AS DATE) = :today
        """), {'arid': student_arid, 'today': today}).fetchone()

        if existing:
            updates = []
            params = {'arid': student_arid, 'today': today}

            if mood_score is not None:
                updates.append("Mood_Score = :mood_score")
                params['mood_score'] = mood_score
            if sleep_hours is not None:
                updates.append("Sleep_Hours = :sleep_hours")
                params['sleep_hours'] = sleep_hours
            if stress_level is not None:
                updates.append("Stress_Level = :stress_level")
                params['stress_level'] = stress_level
            if quiz_subject is not None:
                updates.append("Quiz_Subject = :quiz_subject")
                params['quiz_subject'] = quiz_subject
            if assignment_due_date is not None:
                updates.append("Assignment_Due_Date = :assignment_due_date")
                params['assignment_due_date'] = assignment_due_date
            if note is not None:
                updates.append("Note = :note")
                params['note'] = note
            if remedies_count is not None:
                updates.append("Remedies_Completed_Count = :remedies_count")
                params['remedies_count'] = remedies_count

            if updates:
                query = f"""
                    UPDATE Daily_Checkins 
                    SET {', '.join(updates)}, Checkin_Date = GETDATE()
                    WHERE Student_Arid_No = :arid AND CAST(Checkin_Date AS DATE) = :today
                """
                db.session.execute(text(query), params)
        else:
            db.session.execute(text("""
                INSERT INTO Daily_Checkins 
                (Student_Arid_No, Checkin_Date, Mood_Score, Sleep_Hours, Stress_Level,
                 Quiz_Subject, Assignment_Due_Date, Note, Remedies_Completed_Count)
                VALUES (:arid, GETDATE(), :mood_score, :sleep_hours, :stress_level,
                        :quiz_subject, :assignment_due_date, :note, :remedies_count)
            """), {
                'arid': student_arid,
                'mood_score': mood_score,
                'sleep_hours': sleep_hours,
                'stress_level': stress_level,
                'quiz_subject': quiz_subject,
                'assignment_due_date': assignment_due_date,
                'note': note,
                'remedies_count': remedies_count
            })

    except Exception as e:
        import traceback
        print(f"[Daily_Checkins Update ERROR] {traceback.format_exc()}")


def _update_student_family_status(student_arid, checkin_data):
    """Auto-update Mother_Status/Father_Status if loss reported in daily check-in"""
    try:
        # Check Q6 answer (Family_Change_Status)
        family_change = None
        if 'Family_Change_Status' in checkin_data:
                    family_change = str(checkin_data['Family_Change_Status'].get('value', '')).lower().strip()
        
        # Only proceed if student selected "loss in family"
        if family_change == 'loss in family':
            # Check Q7 answer (who was lost)
            loss_related_to = None
            if 'Loss_Related_To' in checkin_data:
                loss_related_to = str(checkin_data['Loss_Related_To'].get('value', '')).lower()
            
            if loss_related_to == 'mother':
                db.session.execute(text("""
                    UPDATE Students 
                    SET Mother_Status = 'Deceased'
                    WHERE Student_Arid_No = :arid
                """), {'arid': student_arid})
                print(f"[Family Status] Updated Mother_Status to Deceased for {student_arid}")
                
            elif loss_related_to == 'father':
                db.session.execute(text("""
                    UPDATE Students 
                    SET Father_Status = 'Deceased'
                    WHERE Student_Arid_No = :arid
                """), {'arid': student_arid})
                print(f"[Family Status] Updated Father_Status to Deceased for {student_arid}")
                
    except Exception as e:                # ← CORRECT: matches 'try:' indentation (4 spaces)
        import traceback
        print(f"[Family Status Update ERROR] {traceback.format_exc()}")
        # Don't rollback - this is secondary to main submission


def _extract_numeric(data, column):
    if column in data:
        val = data[column]['value']
        if val is not None:
            try:
                return float(val)
            except (ValueError, TypeError):
                return None
    return None


def _extract_text(data, column):
    if column in data:
        val = data[column]['text']
        if val:
            return str(val)
        val = data[column]['value']
        if val:
            return str(val)
    return None


# ============================================
# GET STUDENT ANSWER HISTORY
# ============================================
@daily_questions_bp.route('/daily-answers/student/<string:student_arid>', methods=['GET'])
def get_student_answer_history(student_arid):
    """Get student's daily answer history"""
    try:
        days = request.args.get('days', 30, type=int)

        result = db.session.execute(text("""
            SELECT 
                a.Answer_ID,
                a.Student_ARID,
                a.D_Question_ID,
                q.Question_Text,
                a.Answer_Value,
                a.Text_Answer,
                a.Target_Column,
                a.Input_Type,
                a.Answered_At
            FROM Student_Daily_Answers a
            JOIN Daily_Question_Bank q ON a.D_Question_ID = q.D_Question_ID
            WHERE a.Student_ARID = :arid
            AND a.Answered_At >= DATEADD(day, -:days, GETDATE())
            ORDER BY a.Answered_At DESC
        """), {'arid': student_arid, 'days': days})

        answers = []
        for row in result:
            answers.append({
                'Answer_ID': row[0],
                'Student_ARID': row[1],
                'D_Question_ID': row[2],
                'Question_Text': row[3],
                'Answer_Value': row[4],
                'Text_Answer': row[5],
                'Target_Column': row[6],
                'Input_Type': row[7],
                'Answered_At': row[8].isoformat() if row[8] else None
            })

        return jsonify({
            'success': True,
            'answers': answers,
            'count': len(answers)
        })

    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500