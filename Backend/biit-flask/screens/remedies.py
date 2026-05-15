from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
import traceback

remedies_bp = Blueprint('remedies', __name__)

@remedies_bp.route('/get-student-remedies', methods=['GET'])
def get_student_remedies():
    """Get all remedies assigned to a student with full details"""
    try:
        arid_no = request.args.get('arid_no')
        session_number = request.args.get('session_number', type=int)
        
        if not arid_no:
            return jsonify({'error': 'arid_no is required'}), 400
        
        if session_number:
            result_query = text("""
                SELECT TOP 1 Result_ID 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid_no 
                AND Session_Number = :session_number
                AND Is_Combined = 1
                ORDER BY Result_ID DESC
            """)
            result = db.session.execute(result_query, {
                'arid_no': arid_no,
                'session_number': session_number
            }).fetchone()
        else:
            result_query = text("""
                SELECT TOP 1 Result_ID 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid_no 
                AND Is_Combined = 1
                ORDER BY Date_Taken DESC
            """)
            result = db.session.execute(result_query, {'arid_no': arid_no}).fetchone()
        
        if not result:
            return jsonify({
                'success': True,
                'remedies': [],
                'completed_count': 0,
                'total_active': 0,
                'has_advisor': False,
                'advisor': None
            })
        
        result_id = result[0]
        
        query = text("""
            SELECT 
                sra.Assignment_ID,
                sra.Result_ID,
                sra.Status,
                sra.Date_Assigned,
                sra.Completion_Date,
                sra.Notes,
                rl.Remedy_ID,
                rl.Title,
                rl.Description,
                rl.Remedy_Type,
                rl.Duration_Minutes,
                rl.Target_Disease,
                rl.Resource_Link,
                rl.Image_Path
            FROM Student_Remedy_Assignment sra
            JOIN Remedy_Library rl ON sra.Remedy_ID = rl.Remedy_ID
            WHERE sra.Result_ID = :result_id
            AND rl.Is_Active = 1
            ORDER BY sra.Date_Assigned DESC
        """)
        
        remedies_result = db.session.execute(query, {'result_id': result_id})
        
        remedies = []
        completed_count = 0
        
        for row in remedies_result:
            status = row[2] or 'Pending'
            if status == 'Completed':
                completed_count += 1
                
            remedies.append({
                'Assignment_ID': row[0],
                'Result_ID': row[1],
                'Status': status,
                'Date_Assigned': row[3].strftime('%Y-%m-%d') if row[3] else None,
                'Completion_Date': row[4].strftime('%Y-%m-%d') if row[4] else None,
                'Notes': row[5],
                'Remedy_ID': row[6],
                'Title': row[7],
                'Description': row[8],
                'Remedy_Type': row[9],
                'Duration_Minutes': row[10],
                'Target_Disease': row[11],
                'Resource_Link': row[12],
                'Image_Path': row[13]
            })
        
        advisor = None
        has_advisor = False
        
        return jsonify({
            'success': True,
            'remedies': remedies,
            'completed_count': completed_count,
            'total_active': len(remedies),
            'has_advisor': has_advisor,
            'advisor': advisor
        })
        
    except Exception as e:
        print(f"Error fetching remedies: {str(e)}")
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500


@remedies_bp.route('/update-remedy-status', methods=['POST'])
def update_remedy_status():
    """Update the status of a remedy assignment"""
    try:
        data = request.get_json()
        
        assignment_id = data.get('assignment_id')
        new_status = data.get('status')
        
        if not assignment_id or not new_status:
            return jsonify({'error': 'assignment_id and status are required'}), 400
        
        valid_statuses = ['Pending', 'In Progress', 'Completed', 'Skipped']
        if new_status not in valid_statuses:
            return jsonify({'error': f'Invalid status. Must be one of: {valid_statuses}'}), 400
        
        check_query = text("SELECT COUNT(*) FROM Student_Remedy_Assignment WHERE Assignment_ID = :assignment_id")
        count = db.session.execute(check_query, {'assignment_id': assignment_id}).fetchone()[0]
        
        if count == 0:
            return jsonify({'error': f'Assignment {assignment_id} not found'}), 404
        
        update_query = text("""
            UPDATE Student_Remedy_Assignment
            SET Status = :status,
                Completion_Date = CASE 
                    WHEN :status = 'Completed' THEN GETDATE() 
                    ELSE Completion_Date
                END
            WHERE Assignment_ID = :assignment_id
        """)
        
        db.session.execute(update_query, {
            'status': new_status,
            'assignment_id': assignment_id
        })
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Status updated to {new_status}'
        })
        
    except Exception as e:
        db.session.rollback()
        print(f"Error updating remedy status: {str(e)}")
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500
    
@remedies_bp.route('/remedies', methods=['GET'])
def get_all_remedies():
    """Get all remedies from Remedy_Library"""
    try:
        query = text("""
            SELECT 
                Remedy_ID, Title, Description, Remedy_Type, 
                Target_Disease, Target_Severity, Duration_Minutes,
                Linked_Sub_Category_ID, Resource_Link, Is_Active, Image_Path
            FROM Remedy_Library
            WHERE Is_Active = 1
            ORDER BY Remedy_ID DESC
        """)
        
        result = db.session.execute(query)
        remedies = []
        
        for row in result:
            remedies.append({
                'Remedy_ID': row[0],
                'Title': row[1],
                'Description': row[2],
                'Remedy_Type': row[3],
                'Target_Disease': row[4],
                'Target_Severity': row[5],
                'Duration_Minutes': row[6],
                'Linked_Sub_Category_ID': row[7],
                'Resource_Link': row[8],
                'Is_Active': row[9],
                'Image_Path': row[10]
            })
            
        return jsonify({'success': True, 'remedies': remedies})
        
    except Exception as e:
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500


@remedies_bp.route('/remedies/create', methods=['POST'])
def create_remedy():
    """Create a new remedy in Remedy_Library (Advisor only)"""
    try:
        data = request.get_json()
        
        title = data.get('title')
        description = data.get('description')
        remedy_type = data.get('remedy_type')
        target_disease = data.get('target_disease')
        target_severity = data.get('target_severity', 'Low')
        duration_minutes = data.get('duration_minutes', 15)
        
        if not title or not description or not remedy_type or not target_disease:
            return jsonify({
                'error': 'title, description, remedy_type, and target_disease are required'
            }), 400
        
        linked_sub_category = data.get('linked_sub_category_id')
        resource_link = data.get('resource_link', '')
        image_path = data.get('image_path', '')
        is_active = data.get('is_active', True)
        
        # FIXED: Use OUTPUT INSERTED.Remedy_ID to get ID back immediately
        insert_query = text("""
            INSERT INTO Remedy_Library (
                Title, Description, Remedy_Type, Target_Disease,
                Target_Severity, Duration_Minutes, Linked_Sub_Category_ID,
                Resource_Link, Is_Active, Image_Path
            ) OUTPUT INSERTED.Remedy_ID
            VALUES (
                :title, :description, :remedy_type, :target_disease,
                :target_severity, :duration_minutes, :linked_sub_category,
                :resource_link, :is_active, :image_path
            );
        """)
        
        result = db.session.execute(insert_query, {
            'title': title,
            'description': description,
            'remedy_type': remedy_type,
            'target_disease': target_disease,
            'target_severity': target_severity,
            'duration_minutes': duration_minutes,
            'linked_sub_category': linked_sub_category,
            'resource_link': resource_link,
            'is_active': 1 if is_active else 0,
            'image_path': image_path
        })
        
        # FIXED: Fetch the ID from OUTPUT clause BEFORE commit
        row = result.fetchone()
        remedy_id = row[0] if row else None
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Remedy created successfully',
            'remedy_id': remedy_id
        }), 201
        
    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500

@remedies_bp.route('/remedies/<int:remedy_id>', methods=['PUT'])
def update_remedy(remedy_id):
    """Update an existing remedy"""
    try:
        data = request.get_json()
        
        check = db.session.execute(
            text("SELECT Remedy_ID FROM Remedy_Library WHERE Remedy_ID = :id"),
            {'id': remedy_id}
        ).fetchone()
        
        if not check:
            return jsonify({'error': 'Remedy not found'}), 404
        
        db.session.execute(text("""
            UPDATE Remedy_Library SET
                Title = :title,
                Description = :description,
                Remedy_Type = :remedy_type,
                Target_Disease = :target_disease,
                Target_Severity = :target_severity,
                Duration_Minutes = :duration_minutes,
                Linked_Sub_Category_ID = :linked_sub_category,
                Resource_Link = :resource_link,
                Image_Path = :image_path,
                Is_Active = :is_active
            WHERE Remedy_ID = :remedy_id
        """), {
            'remedy_id': remedy_id,
            'title': data.get('title'),
            'description': data.get('description'),
            'remedy_type': data.get('remedy_type'),
            'target_disease': data.get('target_disease'),
            'target_severity': data.get('target_severity'),
            'duration_minutes': data.get('duration_minutes'),
            'linked_sub_category': data.get('linked_sub_category_id'),
            'resource_link': data.get('resource_link', ''),
            'image_path': data.get('image_path', ''),
            'is_active': 1 if data.get('is_active', True) else 0
        })
        
        db.session.commit()
        return jsonify({'success': True, 'message': 'Remedy updated successfully'})
        
    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500


@remedies_bp.route('/remedies/<int:remedy_id>', methods=['DELETE'])
def delete_remedy(remedy_id):
    """Soft delete a remedy"""
    try:
        result = db.session.execute(
            text("UPDATE Remedy_Library SET Is_Active = 0 WHERE Remedy_ID = :id"),
            {'id': remedy_id}
        )
        db.session.commit()
        
        if result.rowcount == 0:
            return jsonify({'error': 'Remedy not found'}), 404
            
        return jsonify({'success': True, 'message': 'Remedy deleted successfully'})
        
    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500


@remedies_bp.route('/remedies/assign', methods=['POST'])
def assign_remedy_to_student():
    """Assign a remedy to a student by advisor"""
    try:
        data = request.get_json()
        
        remedy_id = data.get('remedy_id')
        student_arid_no = data.get('student_arid_no')
        advisor_id = data.get('advisor_id')
        due_date = data.get('due_date')
        notes = data.get('notes', '')
        
        if not remedy_id or not student_arid_no:
            return jsonify({'error': 'remedy_id and student_arid_no are required'}), 400
        
        # Use your existing Student_Remedy_Assignment table structure
        db.session.execute(text("""
            INSERT INTO Student_Remedy_Assignment (
                Remedy_ID, Student_ARID_No, Advisor_ID, 
                Date_Assigned, Due_Date, Notes, Status
            ) VALUES (
                :remedy_id, :student_arid_no, :advisor_id,
                GETDATE(), :due_date, :notes, 'Pending'
            )
        """), {
            'remedy_id': remedy_id,
            'student_arid_no': student_arid_no,
            'advisor_id': advisor_id,
            'due_date': due_date,
            'notes': notes
        })
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Remedy assigned to student successfully'
        }), 201
        
    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500

@remedies_bp.route('/sub-categories', methods=['GET'])
def get_sub_categories():
    """Get all sub-categories for dropdown selection"""
    try:
        query = text("""
            SELECT Sub_Category_ID, Sub_Category_Code, Sub_Category_Name, Category_Code
            FROM Sub_Categories
            WHERE Is_Active = 1
            ORDER BY Category_Code, Sub_Category_Code
        """)
        
        result = db.session.execute(query)
        categories = []
        
        for row in result:
            categories.append({
                'Sub_Category_ID': row[0],
                'Sub_Category_Code': row[1],
                'Sub_Category_Name': row[2],
                'Category_Code': row[3]
            })
            
        return jsonify({'success': True, 'sub_categories': categories})
        
    except Exception as e:
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500