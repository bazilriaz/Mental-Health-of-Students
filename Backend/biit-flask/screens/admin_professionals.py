from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
import traceback

admin_professionals_bp = Blueprint('admin_professionals', __name__)

# ============================================================================
# GET ALL PROFESSIONALS (for Admin AND Advisor)
# ============================================================================
@admin_professionals_bp.route('/api/admin/professionals', methods=['GET'])
@admin_professionals_bp.route('/api/advisor/professionals', methods=['GET'])
def get_all_professionals():
    """Get all mental health professionals for admin/advisor management"""
    try:
        query = text("""
            SELECT 
                Professional_ID,
                Full_Name,
                Designation,
                Specialization,
                Email,
                Contact_Number,
                Clinic_Name,
                Clinic_Address,
                Available_Hours,
                Is_Active,
                Created_At,
                Last_Login
            FROM dbo.Mental_Health_Professionals
            ORDER BY Full_Name ASC
        """)

        result = db.session.execute(query)
        columns = result.keys()
        professionals = []

        for row in result.fetchall():
            prof = dict(zip(columns, row))
            # Format dates for JSON
            for key in ['Created_At', 'Last_Login', 'PIN_Expiry']:
                if prof.get(key):
                    prof[key] = prof[key].isoformat() if hasattr(prof[key], 'isoformat') else str(prof[key])
            # Convert BIT to boolean
            prof['Is_Active'] = bool(prof.get('Is_Active'))
            professionals.append(prof)

        return jsonify({
            'success': True,
            'professionals': professionals,
            'count': len(professionals)
        })

    except Exception as e:
        traceback.print_exc()
        return jsonify({'success': False, 'error': str(e)}), 500


# ============================================================================
# ADD NEW PROFESSIONAL (Admin AND Advisor)
# ============================================================================
@admin_professionals_bp.route('/api/admin/professionals', methods=['POST'])
@admin_professionals_bp.route('/api/advisor/professionals', methods=['POST'])
def add_professional():
    """Add a new mental health professional"""
    try:
        data = request.get_json()

        # Validate required fields
        required_fields = ['Full_Name', 'Designation', 'Specialization', 'Email', 
                          'Contact_Number', 'Clinic_Name', 'Clinic_Address', 'Available_Hours']
        for field in required_fields:
            if not data.get(field):
                return jsonify({'success': False, 'message': f'{field} is required'}), 400

        # ✅ FIXED: Use OUTPUT clause to get inserted ID without separate SELECT
        query = text("""
            INSERT INTO dbo.Mental_Health_Professionals (
                Full_Name, Designation, Specialization, Email,
                Contact_Number, Clinic_Name, Clinic_Address,
                Available_Hours, Is_Active, Created_At
            ) 
            OUTPUT INSERTED.Professional_ID
            VALUES (
                :full_name, :designation, :specialization, :email,
                :contact_number, :clinic_name, :clinic_address,
                :available_hours, :is_active, GETDATE()
            );
        """)

        result = db.session.execute(query, {
            'full_name': data.get('Full_Name'),
            'designation': data.get('Designation'),
            'specialization': data.get('Specialization'),
            'email': data.get('Email'),
            'contact_number': data.get('Contact_Number'),
            'clinic_name': data.get('Clinic_Name'),
            'clinic_address': data.get('Clinic_Address'),
            'available_hours': data.get('Available_Hours'),
            'is_active': 1 if data.get('Is_Active', True) else 0
        })

        row = result.fetchone()
        professional_id = row[0] if row else None

        db.session.commit()

        return jsonify({
            'success': True,
            'message': 'Professional added successfully',
            'professional_id': int(professional_id) if professional_id else None
        }), 201

    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# UPDATE PROFESSIONAL (Admin AND Advisor)
# ============================================================================
@admin_professionals_bp.route('/api/admin/professionals/<int:professional_id>', methods=['PUT'])
@admin_professionals_bp.route('/api/advisor/professionals/<int:professional_id>', methods=['PUT'])
def update_professional(professional_id):
    """Update an existing mental health professional"""
    try:
        data = request.get_json()

        query = text("""
            UPDATE dbo.Mental_Health_Professionals
            SET 
                Full_Name = :full_name,
                Designation = :designation,
                Specialization = :specialization,
                Email = :email,
                Contact_Number = :contact_number,
                Clinic_Name = :clinic_name,
                Clinic_Address = :clinic_address,
                Available_Hours = :available_hours,
                Is_Active = :is_active
            WHERE Professional_ID = :professional_id
        """)

        db.session.execute(query, {
            'professional_id': professional_id,
            'full_name': data.get('Full_Name'),
            'designation': data.get('Designation'),
            'specialization': data.get('Specialization'),
            'email': data.get('Email'),
            'contact_number': data.get('Contact_Number'),
            'clinic_name': data.get('Clinic_Name'),
            'clinic_address': data.get('Clinic_Address'),
            'available_hours': data.get('Available_Hours'),
            'is_active': 1 if data.get('Is_Active', True) else 0
        })

        db.session.commit()

        return jsonify({
            'success': True,
            'message': 'Professional updated successfully'
        })

    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# DELETE PROFESSIONAL (Soft Delete - Set Inactive) (Admin AND Advisor)
# ============================================================================
@admin_professionals_bp.route('/api/admin/professionals/<int:professional_id>', methods=['DELETE'])
@admin_professionals_bp.route('/api/advisor/professionals/<int:professional_id>', methods=['DELETE'])
def delete_professional(professional_id):
    """Soft delete a professional (set Is_Active = 0)"""
    try:
        query = text("""
            UPDATE dbo.Mental_Health_Professionals
            SET Is_Active = 0
            WHERE Professional_ID = :professional_id
        """)

        db.session.execute(query, {'professional_id': professional_id})
        db.session.commit()

        return jsonify({
            'success': True,
            'message': 'Professional deleted successfully'
        })

    except Exception as e:
        db.session.rollback()
        traceback.print_exc()
        return jsonify({'success': False, 'message': str(e)}), 500