from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
import json

admin_profile_bp = Blueprint('admin_profile', __name__)


def parse_options(options_json_str):
    """Parse Options_JSON from DB - handles both List and Map formats"""
    if not options_json_str or options_json_str in (None, 'NULL', 'null', '', '[]', '{}'):
        return []
    
    try:
        parsed = json.loads(options_json_str)
        
        if isinstance(parsed, list):
            return [str(item) for item in parsed]
        elif isinstance(parsed, dict):
            return [str(key) for key in parsed.keys()]
        else:
            return []
    except (json.JSONDecodeError, TypeError):
        return []


@admin_profile_bp.route('/api/admin/profile-questions', methods=['GET'])
def get_all_profile_questions():
    try:
        result = db.session.execute(
            text("""
                SELECT PQ_ID, Question_Text, Input_Type, Target_Column,
                       Options_JSON, Is_Mandatory, Display_Order
                FROM Profile_Question_Bank
                ORDER BY Display_Order ASC, PQ_ID ASC
            """)
        )
        
        questions = []
        for row in result:
            options = parse_options(row[4])
            
            questions.append({
                'pq_id': row[0],
                'question_text': row[1],
                'input_type': row[2],
                'target_column': row[3],
                'options': options,
                'is_mandatory': bool(row[5]) if row[5] is not None else True,
                'display_order': row[6] if row[6] is not None else 0
            })
        
        return jsonify({
            'success': True,
            'count': len(questions),
            'questions': questions
        })
        
    except Exception as e:
        import traceback
        print(traceback.format_exc())
        return jsonify({'success': False, 'message': str(e)}), 500


@admin_profile_bp.route('/api/admin/profile-questions', methods=['POST'])
def add_profile_question():
    try:
        data = request.get_json()
        
        required_fields = ['question_text', 'input_type', 'target_column']
        for field in required_fields:
            if not data.get(field):
                return jsonify({'success': False, 'message': f'{field} is required'}), 400
        
        question_text = data.get('question_text')
        input_type = data.get('input_type')
        target_column = data.get('target_column')
        options = data.get('options', [])
        is_mandatory = 1 if data.get('is_mandatory', True) else 0
        display_order = data.get('display_order', 0)
        
        safe_target = ''.join(c for c in target_column if c.isalnum() or c == '_')
        if not safe_target:
            return jsonify({'success': False, 'message': 'Invalid target column name'}), 400
        
        options_json = json.dumps(options) if options else None
        
        # Check if target_column already exists
        existing = db.session.execute(
            text("SELECT PQ_ID FROM Profile_Question_Bank WHERE Target_Column = :target"),
            {'target': safe_target}
        ).fetchone()
        
        if existing:
            return jsonify({
                'success': False, 
                'message': f'Target column "{safe_target}" already mapped to question ID {existing[0]}'
            }), 409
        
        # FIX: Get next PQ_ID manually since it's not auto-increment
        max_id_result = db.session.execute(
            text("SELECT ISNULL(MAX(PQ_ID), 0) + 1 FROM Profile_Question_Bank")
        ).fetchone()
        next_pq_id = max_id_result[0]
        
        db.session.execute(
            text("""
                INSERT INTO Profile_Question_Bank 
                (PQ_ID, Question_Text, Input_Type, Target_Column, Options_JSON, Is_Mandatory, Display_Order)
                VALUES (:pq_id, :text, :input_type, :target, :options, :mandatory, :order)
            """),
            {
                'pq_id': next_pq_id,
                'text': question_text,
                'input_type': input_type,
                'target': safe_target,
                'options': options_json,
                'mandatory': is_mandatory,
                'order': display_order
            }
        )
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Profile question added successfully',
            'pq_id': next_pq_id
        }), 201
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(traceback.format_exc())
        return jsonify({'success': False, 'message': str(e)}), 500


@admin_profile_bp.route('/api/admin/profile-questions/<int:pq_id>', methods=['PUT'])
def update_profile_question(pq_id):
    try:
        data = request.get_json()
        
        existing = db.session.execute(
            text("SELECT PQ_ID FROM Profile_Question_Bank WHERE PQ_ID = :id"),
            {'id': pq_id}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Question not found'}), 404
        
        update_fields = []
        params = {'id': pq_id}
        
        if 'question_text' in data:
            update_fields.append("Question_Text = :text")
            params['text'] = data['question_text']
        
        if 'input_type' in data:
            update_fields.append("Input_Type = :input_type")
            params['input_type'] = data['input_type']
        
        if 'target_column' in data:
            safe_target = ''.join(c for c in data['target_column'] if c.isalnum() or c == '_')
            if not safe_target:
                return jsonify({'success': False, 'message': 'Invalid target column'}), 400
            
            conflict = db.session.execute(
                text("SELECT PQ_ID FROM Profile_Question_Bank WHERE Target_Column = :target AND PQ_ID != :id"),
                {'target': safe_target, 'id': pq_id}
            ).fetchone()
            
            if conflict:
                return jsonify({
                    'success': False,
                    'message': f'Target column "{safe_target}" already used by question {conflict[0]}'
                }), 409
            
            update_fields.append("Target_Column = :target")
            params['target'] = safe_target
        
        if 'options' in data:
            options_json = json.dumps(data['options']) if data['options'] else None
            update_fields.append("Options_JSON = :options")
            params['options'] = options_json
        
        if 'is_mandatory' in data:
            update_fields.append("Is_Mandatory = :mandatory")
            params['mandatory'] = 1 if data['is_mandatory'] else 0
        
        if 'display_order' in data:
            update_fields.append("Display_Order = :order")
            params['order'] = data['display_order']
        
        if not update_fields:
            return jsonify({'success': False, 'message': 'No fields to update'}), 400
        
        query = f"""
            UPDATE Profile_Question_Bank 
            SET {', '.join(update_fields)}
            WHERE PQ_ID = :id
        """
        
        db.session.execute(text(query), params)
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Profile question updated successfully'
        })
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(traceback.format_exc())
        return jsonify({'success': False, 'message': str(e)}), 500


@admin_profile_bp.route('/api/admin/profile-questions/<int:pq_id>', methods=['DELETE'])
def delete_profile_question(pq_id):
    try:
        existing = db.session.execute(
            text("SELECT PQ_ID FROM Profile_Question_Bank WHERE PQ_ID = :id"),
            {'id': pq_id}
        ).fetchone()
        
        if not existing:
            return jsonify({'success': False, 'message': 'Question not found'}), 404
        
        db.session.execute(
            text("DELETE FROM Profile_Question_Bank WHERE PQ_ID = :id"),
            {'id': pq_id}
        )
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Profile question deleted successfully'
        })
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(traceback.format_exc())
        return jsonify({'success': False, 'message': str(e)}), 500