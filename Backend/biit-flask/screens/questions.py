from flask import Blueprint, request, jsonify
from sqlalchemy import text
from config import db
from datetime import date
import json

questions_bp = Blueprint('questions', __name__)

# ============================================================================
# DYNAMIC CONFIGURATION - Read from database options
# ============================================================================

def get_option_config(options_json):
    """
    Dynamically extract configuration from Options_JSON.
    Returns: {'values': [0,1,2,3,4], 'labels': ['Never','Rarely',...], 'max': 4, 'continue_threshold': 2}
    """
    if not options_json:
        return {'values': [0, 1, 2, 3, 4], 'labels': ['Never', 'Rarely', 'Sometimes', 'Often', 'Always'], 
                'max': 4, 'continue_threshold': 2, 'is_boolean': False}
    
    try:
        if isinstance(options_json, str):
            options_dict = json.loads(options_json)
        else:
            options_dict = options_json
        
        # Handle both {"Label": value} and [{"label": "x", "value": y}] formats
        if isinstance(options_dict, dict):
            labels = list(options_dict.keys())
            values = list(options_dict.values())
        elif isinstance(options_dict, list):
            labels = [opt.get('label', opt.get('text', f'Option {i}')) for i, opt in enumerate(options_dict)]
            values = [opt.get('value', opt.get('score', i)) for i, opt in enumerate(options_dict)]
        else:
            raise ValueError("Unknown options format")
        
        # Sort by value to ensure order
        sorted_pairs = sorted(zip(values, labels), key=lambda x: x[0])
        values = [v for v, l in sorted_pairs]
        labels = [l for v, l in sorted_pairs]
        
        max_val = max(values) if values else 4
        min_val = min(values) if values else 0
        
        # Dynamic threshold: upper half of scale continues deeper
        # For 0-4: threshold = 2 (Sometimes, Often, Always)
        # For 0-5: threshold = 3
        # For 1-5: threshold = 3
        range_size = max_val - min_val
        continue_threshold = min_val + (range_size // 2)
        
        # Detect boolean (only 2 options with Yes/No type labels)
        is_boolean = len(values) == 2 and any('yes' in str(l).lower() for l in labels)
        
        return {
            'values': values,
            'labels': labels,
            'max': max_val,
            'min': min_val,
            'continue_threshold': continue_threshold,
            'is_boolean': is_boolean,
            'range_size': range_size
        }
    except Exception as e:
        print(f"[Option Config Error] {e}, using defaults")
        return {'values': [0, 1, 2, 3, 4], 'labels': ['Never', 'Rarely', 'Sometimes', 'Often', 'Always'], 
                'max': 4, 'min': 0, 'continue_threshold': 2, 'is_boolean': False, 'range_size': 4}

def should_continue_deeper(response_value, score, options_config):
    """
    Dynamically determine if we should continue deeper based on response and option config.
    """
    response_str = str(response_value).strip().lower()
    
    # Check by label (case insensitive)
    continue_labels = [l.lower() for l in options_config['labels'] 
                      if options_config['values'][options_config['labels'].index(l)] >= options_config['continue_threshold']]
    skip_labels = [l.lower() for l in options_config['labels'] 
                  if options_config['values'][options_config['labels'].index(l)] < options_config['continue_threshold']]
    
    if response_str in continue_labels:
        return True, "label_match_continue"
    if response_str in skip_labels:
        return False, "label_match_skip"
    
    # Check by numeric score
    if isinstance(score, (int, float)):
        if score >= options_config['continue_threshold']:
            return True, f"score_{score}>={options_config['continue_threshold']}"
        else:
            return False, f"score_{score}<{options_config['continue_threshold']}"
    
    # Boolean handling
    if options_config['is_boolean']:
        if 'yes' in response_str or score > 0:
            return True, "boolean_yes"
        else:
            return False, "boolean_no"
    
    # Default: conservative (don't continue if unclear)
    return False, "default_skip"

def calculate_max_possible_score(question_data, answers_count=1):
    """
    Calculate max possible score dynamically from question options.
    """
    options_json = question_data.get('options') if isinstance(question_data, dict) else None
    
    if not options_json and isinstance(question_data, (list, tuple)) and len(question_data) > 5:
        # Try to extract from database result tuple
        try:
            options_json = question_data[5]  # Options_JSON column index
        except:
            pass
    
    config = get_option_config(options_json)
    weight = 1.0
    
    # Try to get weight from question data
    if isinstance(question_data, dict):
        weight = question_data.get('weight', 1.0)
    elif isinstance(question_data, (list, tuple)) and len(question_data) > 7:
        try:
            weight = float(question_data[7]) if question_data[7] is not None else 1.0
        except:
            pass
    
    return config['max'] * weight * answers_count, config

# ============================================================================
# QUESTION DOMAIN ANALYSIS (unchanged logic, dynamic implementation)
# ============================================================================

def analyze_question_domain(question_text):
    """Extract specific reason from question text"""
    text_lower = question_text.lower()
    
    domains = {
        'Academic Pressure': ['academic', 'study load', 'lectures', 'exams', 'grades', 'university', 'study', 'cgpa', 'marks', 'failure', 'education', 'gpa', 'backlog', 'cs/it', 'degree', 'english', 'assignment', 'deadline', 'presentation', 'fyp', 'project', 'attendance', 'course', 'semester'],
        'Financial Stress': ['financial', 'fees', 'paying', 'money', 'expense', 'cost', 'afford', 'tuition', 'semester fees', 'sponsorship', 'scholarship', 'debt', 'loan', 'funding', 'rent', 'hostel fees'],
        'Family Issues': ['family', 'parents', 'home atmosphere', 'mother', 'father', 'domestic', 'house', 'parental', 'guardian', 'relative'],
        'Living Conditions': ['hostel', 'living situation', 'rental', 'noise', 'roommate', 'accommodation', 'day scholar', 'residential', 'mess', 'food', 'infrastructure', 'internet', 'wifi', 'electricity'],
        'Social Isolation': ['lonely', 'excluded', 'friends', 'isolated', 'peer', 'social circle', 'group project', 'belonging', 'rejected', 'outsider'],
        'Relationship Issues': ['relationship', 'single', 'engaged', 'partner', 'romantic', 'boyfriend', 'girlfriend', 'marriage', 'dating', 'breakup'],
        'Physical Health': ['physical health', 'sleep', 'eating', 'appetite', 'fatigue', 'exhausted', 'tired', 'body', 'sickness', 'panic', 'headache', 'pain', 'illness', 'hospital', 'medical'],
        'Safety Concerns': ['unsafe', 'threatened', 'harassed', 'security', 'danger', 'scared', 'fear', 'harassment', 'blackmail', 'stolen', 'theft', 'robbery', 'assault', 'violence', 'stalking'],
        'Career Anxiety': ['future', 'job', 'career', 'placement', 'uncertain', 'fyp', 'final year project', 'employment', 'interview', 'company', 'jobless', 'unemployed', 'market', 'industry', 'skill'],
        'Institutional Stress': ['75% attendance', 'lms', 'portal', 'crashes', 'registration', 'administrative', 'deadlines', 'admin', 'teacher', 'grading', 'bias', 'fine', 'policy'],
        'Behavioral Issues': ['procrastination', 'habits', 'scrolling', 'gaming', 'phone', 'addiction', 'substance', 'smoking', 'screen time', 'pornography', 'masturbation', 'vaping', 'gaming', 'tiktok', 'reels'],
        'Self-Esteem': ['confidence', 'self-worth', 'not good enough', 'insecure', 'inferior', 'hopeless', 'useless', 'regret', 'fraud', 'impostor', 'compare', 'perfection', 'failure'],
        'Spiritual/Religious': ['spiritual', 'religious', 'faith', 'prayer', 'blessings', 'god', 'sins', 'meaningless', 'purpose', 'belief', 'mosque', 'church', 'temple']
    }
    
    scores = {}
    for domain, keywords in domains.items():
        score = sum(2 if keyword in text_lower else 0 for keyword in keywords)
        if score > 0:
            scores[domain] = score
    
    if scores:
        return max(scores, key=scores.get)
    return 'General Stress'

def map_reason_to_category_id(reason):
    """Map screening reason to Category_ID"""
    reason_lower = reason.lower()
    
    mapping = {
        'academic': 1, 'study': 1, 'education': 1, 'english': 1, 'assignment': 1,
        'institutional': 2, 'admin': 2, 'portal': 2, 'lms': 2, 'attendance': 2, 'teacher': 2,
        'financial': 3, 'money': 3, 'fees': 3, 'debt': 3, 'funding': 3,
        'self': 4, 'confidence': 4, 'esteem': 4, 'perfection': 4, 'compare': 4,
        'social': 5, 'lonely': 5, 'friend': 5, 'isolated': 5, 'exclude': 5,
        'transport': 6, 'commute': 6, 'travel': 6, 'bus': 6, 'van': 6,
        'living': 7, 'residence': 7, 'hostel': 7, 'room': 7, 'mess': 7,
        'family': 8, 'parent': 8, 'home': 8, 'domestic': 8,
        'career': 9, 'job': 9, 'future': 9, 'employment': 9, 'interview': 9,
        'physical': 10, 'health': 10, 'sleep': 10, 'body': 10, 'medical': 10,
        'spiritual': 11, 'religious': 11, 'faith': 11, 'god': 11, 'prayer': 11,
        'addiction': 12, 'behavioral': 12, 'gaming': 12, 'smoking': 12, 'habit': 12,
        'safety': 13, 'harassment': 13, 'unsafe': 13, 'threat': 13, 'violence': 13,
    }
    
    for key, cat_id in mapping.items():
        if key in reason_lower:
            return cat_id
    
    return None

def get_category_prefix_from_id(category_id):
    """Get subcategory prefix from category ID"""
    prefix_map = {
        1: 'AC', 2: 'IA', 3: 'FC', 4: 'SP', 5: 'SC',
        6: 'CT', 7: 'RE', 8: 'FD', 9: 'CF', 10: 'PH',
        11: 'SE', 12: 'AD', 13: 'SH'
    }
    return prefix_map.get(category_id, 'AC')

def get_next_session_number(arid_no):
    """Get next session number for student"""
    result = db.session.execute(
        text("""
            SELECT MAX(Session_Number) 
            FROM Diagnosis_Results 
            WHERE Student_Arid_No = :arid
        """),
        {'arid': arid_no}
    ).fetchone()
    
    current_max = result[0] or 0
    return current_max + 1

def _format_question(result):
    """Format database query result into a standardized question dictionary"""
    # Handle both dict and tuple results
    if isinstance(result, dict):
        return {
            'id': int(result.get('Question_ID', result.get('id'))) if result.get('Question_ID', result.get('id')) else None,
            'text': str(result.get('Question_Text', result.get('text', ''))),
            'category': str(result.get('Category_Name', result.get('category', 'General'))),
            'sub_category_id': str(result.get('Sub_Category_ID', result.get('sub_category_id'))) if result.get('Sub_Category_ID', result.get('sub_category_id')) else None,
            'target_disease': str(result.get('Target_Disease', result.get('target_disease', ''))),
            'options': result.get('Options_JSON', result.get('options', [])),
            'sub_category_name': str(result.get('Sub_Category_Name', result.get('sub_category_name', result.get('Issue_Name', '')))) if result.get('Sub_Category_Name', result.get('sub_category_name', result.get('Issue_Name'))) else '',
            'weight': float(result.get('Question_Weight', result.get('weight', 1.0))) if result.get('Question_Weight', result.get('weight')) is not None else 1.0,
            'level': int(result.get('Question_Level', result.get('level', 1))) if result.get('Question_Level', result.get('level')) else 1,
            'is_critical': bool(result.get('Is_Critical', result.get('is_critical'))) if result.get('Is_Critical', result.get('is_critical')) is not None else False
        }
    
    # Tuple result from raw SQL
    return {
        'id': int(result[0]) if result[0] else None,
        'text': str(result[1]) if result[1] else '',
        'category': str(result[2]) if result[2] else 'General',
        'sub_category_id': str(result[3]) if result[3] else None,
        'target_disease': str(result[4]) if result[4] else '',
        'options': result[5] if result[5] else [],
        'sub_category_name': str(result[6]) if result[6] else '',
        'weight': float(result[7]) if result[7] is not None else 1.0,
        'level': int(result[8]) if result[8] else 1,
        'is_critical': bool(result[9]) if result[9] is not None else False
    }

# ============================================================================
# DYNAMIC DEEP DIVE - Adaptive based on database configuration
# ============================================================================

@questions_bp.route('/questions/next', methods=['POST'])
def get_next_question():
    """
    RESTRICTED DeepDive - ONLY asks from identified screening categories
    DYNAMIC: Reads option configuration from database for each question
    """
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        previous_answer = data.get('previous_answer', {})
        current_category_id = data.get('current_category_id')
        current_sub_category = data.get('current_sub_category')
        completed_sub_categories = data.get('completed_sub_categories', [])
        completed_categories = data.get('completed_categories', [])
        screening_reasons = data.get('screening_reasons', [])
        asked_question_ids = data.get('asked_question_ids', [])
        
        if not arid_no:
            return jsonify({'success': False, 'message': 'ARID required'}), 400
        
        # Get ONLY the identified category IDs from screening reasons
        identified_category_ids = []
        for reason in screening_reasons:
            cat_id = map_reason_to_category_id(reason)
            if cat_id and cat_id not in identified_category_ids:
                identified_category_ids.append(cat_id)
        
        if not identified_category_ids:
            return jsonify({'success': False, 'message': 'No valid categories from screening'}), 400
        
        prev_qid = previous_answer.get('question_id')
        response_value = previous_answer.get('response_value', '')
        score = previous_answer.get('score', 0)
        
        # DYNAMIC: Get previous question's options to determine threshold
        prev_options_config = None
        if prev_qid:
            prev_q_result = db.session.execute(
                text("SELECT Options_JSON FROM Question_Bank WHERE Question_ID = :qid"),
                {'qid': prev_qid}
            ).fetchone()
            if prev_q_result:
                prev_options_config = get_option_config(prev_q_result[0])
        
        # Use default if no previous question config
        if not prev_options_config:
            prev_options_config = get_option_config(None)
        
        # DYNAMIC: Determine continue/skip based on actual option config
        should_continue, reason = should_continue_deeper(response_value, score, prev_options_config)
        
        print(f"\n[Dynamic DeepDive] {'='*50}")
        print(f"[Dynamic] Student: {arid_no}")
        print(f"[Dynamic] Identified Categories: {identified_category_ids}")
        print(f"[Dynamic] Response: '{response_value}' (score: {score})")
        print(f"[Dynamic] Option Config: max={prev_options_config['max']}, threshold={prev_options_config['continue_threshold']}")
        print(f"[Dynamic] Decision: {'CONTINUE' if should_continue else 'SKIP'} ({reason})")
        
        if should_continue:
            # Issue detected - look for branch questions
            print(f"[Dynamic] Issue detected! Going deeper in {current_sub_category}")
            
            current_asked_ids = asked_question_ids.copy() if asked_question_ids else []
            if prev_qid and prev_qid not in current_asked_ids:
                current_asked_ids.append(prev_qid)
            
            next_question = _get_branch_question(prev_qid, response_value, current_sub_category, current_asked_ids)
            
            if next_question:
                new_asked_ids = current_asked_ids + [next_question['id']]
                
                return jsonify({
                    'success': True,
                    'action': 'continue_deeper',
                    'next_question': next_question,
                    'current_category_id': current_category_id,
                    'current_sub_category': current_sub_category,
                    'completed_sub_categories': completed_sub_categories,
                    'completed_categories': completed_categories,
                    'asked_question_ids': new_asked_ids,
                    'message': f'Issue detected. Exploring deeper: {current_sub_category}',
                    'debug': {'threshold': prev_options_config['continue_threshold'], 'reason': reason}
                })
            else:
                # No more branches - mark subcategory complete
                print(f"[Dynamic] No more branches. Getting next subcategory...")
                
                new_completed_subs = completed_sub_categories.copy()
                if current_sub_category and current_sub_category not in new_completed_subs:
                    new_completed_subs.append(current_sub_category)
                
                next_sub = _get_next_subcategory_in_category(current_category_id, new_completed_subs, asked_question_ids)
                
                if next_sub:
                    next_question = _get_first_question_of_subcategory(next_sub, asked_question_ids)
                    if next_question:
                        return jsonify({
                            'success': True,
                            'action': 'next_subcategory_same_category',
                            'previous_sub_category': current_sub_category,
                            'next_sub_category': next_sub,
                            'next_question': next_question,
                            'current_category_id': current_category_id,
                            'current_sub_category': next_sub,
                            'completed_sub_categories': new_completed_subs,
                            'completed_categories': completed_categories,
                            'asked_question_ids': asked_question_ids + [next_question['id']],
                            'message': f'{current_sub_category} complete. Next: {next_sub}'
                        })
                
                # Category complete - move to next
                new_completed_cats = completed_categories.copy()
                if current_category_id and current_category_id not in new_completed_cats:
                    new_completed_cats.append(current_category_id)
                
                next_cat = _get_next_identified_category(identified_category_ids, new_completed_cats)
                
                if next_cat:
                    next_sub = _get_first_subcategory_of_category(next_cat, new_completed_subs, asked_question_ids)
                    if next_sub:
                        next_question = _get_first_question_of_subcategory(next_sub, asked_question_ids)
                        if next_question:
                            return jsonify({
                                'success': True,
                                'action': 'next_category',
                                'previous_category': current_category_id,
                                'next_category': next_cat,
                                'current_category_id': next_cat,
                                'current_sub_category': next_sub,
                                'completed_sub_categories': new_completed_subs,
                                'completed_categories': new_completed_cats,
                                'next_question': next_question,
                                'asked_question_ids': asked_question_ids + [next_question['id']],
                                'message': f'Category {current_category_id} complete. Starting {next_cat}'
                            })
                
                # All complete
                return jsonify({
                    'success': True,
                    'action': 'complete',
                    'next_question': None,
                    'completed_sub_categories': new_completed_subs,
                    'completed_categories': new_completed_cats,
                    'asked_question_ids': asked_question_ids,
                    'message': 'All identified categories completed'
                })
        
        else:
            # Skip to next subcategory
            print(f"[Dynamic] Issue not significant. Skipping to next subcategory...")
            
            new_completed_subs = completed_sub_categories.copy()
            if current_sub_category and current_sub_category not in new_completed_subs:
                new_completed_subs.append(current_sub_category)
            
            next_sub = _get_next_subcategory_in_category(current_category_id, new_completed_subs, asked_question_ids)
            
            if next_sub:
                next_question = _get_first_question_of_subcategory(next_sub, asked_question_ids)
                if next_question:
                    return jsonify({
                        'success': True,
                        'action': 'skip_to_next_subcategory',
                        'skipped_sub_category': current_sub_category,
                        'next_sub_category': next_sub,
                        'current_category_id': current_category_id,
                        'current_sub_category': next_sub,
                        'completed_sub_categories': new_completed_subs,
                        'completed_categories': completed_categories,
                        'next_question': next_question,
                        'asked_question_ids': asked_question_ids + [next_question['id']],
                        'message': f'{current_sub_category} skipped. Next: {next_sub}'
                    })
            
            # Category complete
            new_completed_cats = completed_categories.copy()
            if current_category_id and current_category_id not in new_completed_cats:
                new_completed_cats.append(current_category_id)
            
            next_cat = _get_next_identified_category(identified_category_ids, new_completed_cats)
            
            if next_cat:
                next_sub = _get_first_subcategory_of_category(next_cat, new_completed_subs, asked_question_ids)
                if next_sub:
                    next_question = _get_first_question_of_subcategory(next_sub, asked_question_ids)
                    if next_question:
                        return jsonify({
                            'success': True,
                            'action': 'next_category',
                            'previous_category': current_category_id,
                            'next_category': next_cat,
                            'current_category_id': next_cat,
                            'current_sub_category': next_sub,
                            'completed_sub_categories': new_completed_subs,
                            'completed_categories': new_completed_cats,
                            'next_question': next_question,
                            'asked_question_ids': asked_question_ids + [next_question['id']],
                            'message': f'Starting category {next_cat}: {next_sub}'
                        })
            
            return jsonify({
                'success': True,
                'action': 'complete',
                'next_question': None,
                'completed_sub_categories': new_completed_subs,
                'completed_categories': new_completed_cats,
                'asked_question_ids': asked_question_ids,
                'message': 'All identified categories completed'
            })
                
    except Exception as e:
        import traceback
        print(f"[Next Question Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

def _get_branch_question(parent_qid, trigger_option, current_sub_category, asked_question_ids=None):
    """Get the next branching question based on parent and trigger"""
    if asked_question_ids is None:
        asked_question_ids = []
    
    exclusion_list = []
    for qid in asked_question_ids:
        if qid is not None:
            int_qid = int(qid) if isinstance(qid, str) and qid.isdigit() else qid
            if int_qid not in exclusion_list:
                exclusion_list.append(int_qid)
    
    if parent_qid is not None:
        int_parent = int(parent_qid) if isinstance(parent_qid, str) and str(parent_qid).isdigit() else parent_qid
        if int_parent not in exclusion_list:
            exclusion_list.append(int_parent)
    
    exclusion_clause = ""
    if exclusion_list:
        ids_str = ','.join(str(qid) for qid in exclusion_list)
        exclusion_clause = f"AND q.Question_ID NOT IN ({ids_str})"
    
    # Try exact match on Trigger_Option
    query = f"""
        SELECT TOP 1
            q.Question_ID, q.Question_Text, c.Category_Name,
            q.Sub_Category_ID, q.Target_Disease, q.Options_JSON,
            sc.Issue_Name as Sub_Category_Name, q.Question_Weight,
            q.Question_Level, q.Is_Critical
        FROM Question_Bank q
        JOIN Categories c ON q.Category_ID = c.Category_ID
        LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
        WHERE q.Parent_Question_ID = :parent_qid
        AND q.Trigger_Option = :trigger
        AND q.Is_Active = 1
        {exclusion_clause}
        ORDER BY q.Question_Level, q.Question_ID
    """
    
    result = db.session.execute(
        text(query),
        {'parent_qid': parent_qid, 'trigger': trigger_option}
    ).fetchone()
    
    # If no exact match, try any child
    if not result:
        query = f"""
            SELECT TOP 1
                q.Question_ID, q.Question_Text, c.Category_Name,
                q.Sub_Category_ID, q.Target_Disease, q.Options_JSON,
                sc.Issue_Name as Sub_Category_Name, q.Question_Weight,
                q.Question_Level, q.Is_Critical
            FROM Question_Bank q
            JOIN Categories c ON q.Category_ID = c.Category_ID
            LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
            WHERE q.Parent_Question_ID = :parent_qid
            AND q.Is_Active = 1
            {exclusion_clause}
            ORDER BY q.Question_Level, q.Question_ID
        """
        
        result = db.session.execute(
            text(query),
            {'parent_qid': parent_qid}
        ).fetchone()
    
    if result:
        question_id = result[0]
        int_qid = int(question_id) if isinstance(question_id, str) else question_id
        if int_qid in exclusion_list:
            return None
        return _format_question(result)
    
    return None

def _get_next_subcategory_in_category(category_id, completed_sub_categories, asked_question_ids=None):
    """Get the next subcategory WITHIN the same category"""
    if asked_question_ids is None:
        asked_question_ids = []
    
    completed_list = "','".join(completed_sub_categories) if completed_sub_categories else 'NONE'
    
    query = f"""
        SELECT DISTINCT TOP 1
            q.Sub_Category_ID,
            sc.Issue_Name
        FROM Question_Bank q
        LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
        WHERE q.Category_ID = :cat_id
        AND q.Question_Type = 'DeepDive'
        AND q.Question_Level = 1
        AND q.Sub_Category_ID NOT IN ('{completed_list}')
        AND q.Is_Active = 1
        ORDER BY q.Sub_Category_ID
    """
    
    result = db.session.execute(
        text(query),
        {'cat_id': category_id}
    ).fetchone()
    
    if result:
        return result[0]
    return None

def _get_first_subcategory_of_category(category_id, completed_sub_categories, asked_question_ids=None):
    """Get the first available subcategory of a category"""
    return _get_next_subcategory_in_category(category_id, completed_sub_categories, asked_question_ids)

def _get_first_question_of_subcategory(sub_category_id, asked_question_ids=None):
    """Get the first (Level 1) question of a subcategory"""
    if asked_question_ids is None:
        asked_question_ids = []
    
    exclusion_clause = ""
    if asked_question_ids:
        valid_ids = []
        for qid in asked_question_ids:
            if qid is not None:
                try:
                    valid_ids.append(int(qid))
                except (ValueError, TypeError):
                    pass
        if valid_ids:
            ids_str = ','.join(str(qid) for qid in valid_ids)
            exclusion_clause = f"AND q.Question_ID NOT IN ({ids_str})"
    
    query = f"""
        SELECT TOP 1
            q.Question_ID, q.Question_Text, c.Category_Name,
            q.Sub_Category_ID, q.Target_Disease, q.Options_JSON,
            sc.Issue_Name as Sub_Category_Name, q.Question_Weight,
            q.Question_Level, q.Is_Critical
        FROM Question_Bank q
        JOIN Categories c ON q.Category_ID = c.Category_ID
        LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
        WHERE q.Sub_Category_ID = :sub_cat
        AND q.Question_Type = 'DeepDive'
        AND q.Question_Level = 1
        AND q.Is_Active = 1
        {exclusion_clause}
        ORDER BY q.Question_ID
    """
    
    result = db.session.execute(
        text(query),
        {'sub_cat': sub_category_id}
    ).fetchone()
    
    if result:
        return _format_question(result)
    return None

def _get_next_identified_category(identified_category_ids, completed_categories):
    """Get next category from IDENTIFIED categories only"""
    for cat_id in identified_category_ids:
        if cat_id not in completed_categories:
            return cat_id
    return None

# ============================================================================
# START DEEP DIVE
# ============================================================================

@questions_bp.route('/questions/deepdive/<arid_no>', methods=['GET'])
def get_deepdive_questions(arid_no):
    """Start DeepDive with the FIRST identified category from screening results"""
    try:
        result = db.session.execute(
            text("""
                SELECT TOP 1 Dominant_Issue_Category
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({
                'success': False,
                'message': 'No screening results found. Complete General Screening first.'
            }), 404
        
        reasons_str = result[0] if result[0] else ''
        reasons = [r.strip() for r in reasons_str.split(',') if r.strip()]
        
        print(f"\n[DeepDive-Start] Student {arid_no}")
        print(f"[DeepDive-Start] Identified Reasons: {reasons}")
        
        identified_category_ids = []
        for reason in reasons:
            cat_id = map_reason_to_category_id(reason)
            if cat_id and cat_id not in identified_category_ids:
                identified_category_ids.append(cat_id)
        
        if not identified_category_ids:
            return jsonify({
                'success': False,
                'message': 'No valid categories identified from screening'
            }), 400
        
        first_category = identified_category_ids[0]
        first_sub = _get_first_subcategory_of_category(first_category, [], [])
        
        if not first_sub:
            return jsonify({
                'success': False,
                'message': f'No questions found for category {first_category}'
            }), 404
        
        first_question = _get_first_question_of_subcategory(first_sub, [])
        
        if not first_question:
            return jsonify({
                'success': False,
                'message': f'No questions found in subcategory {first_sub}'
            }), 404
        
        # DYNAMIC: Send option configuration to frontend
        options_config = get_option_config(first_question.get('options'))
        
        return jsonify({
            'success': True,
            'is_adaptive': True,
            'is_restricted': True,
            'based_on_reasons': reasons,
            'identified_category_ids': identified_category_ids,
            'current_category_id': first_category,
            'current_sub_category': first_sub,
            'completed_sub_categories': [],
            'completed_categories': [],
            'first_question': first_question,
            'asked_question_ids': [first_question['id']],
            'total_categories': len(identified_category_ids),
            'option_config': options_config,  # DYNAMIC: Frontend uses this
            'message': f'Starting with {get_category_prefix_from_id(first_category)}: {first_sub}'
        })
        
    except Exception as e:
        import traceback
        print(f"[DeepDive Start Error] {traceback.format_exc()}")
        return jsonify({
            'success': False,
            'message': f'Error starting deep dive: {str(e)}'
        }), 500

# ============================================================================
# SUBMIT DEEP DIVE - DYNAMIC SCORING
# ============================================================================

@questions_bp.route('/submit-deepdive', methods=['POST'])
def submit_deepdive():
    """Submit DeepDive answers - DYNAMIC scoring based on actual option scales"""
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        answers = data.get('answers', [])
        screening_result = data.get('screening_result', {})
        is_adaptive = data.get('is_adaptive', False)
        
        print(f"[DEBUG] Received {len(answers)} answers, Adaptive: {is_adaptive}")
        
        if not arid_no or len(answers) == 0:
            return jsonify({
                'success': False,
                'message': 'ARID and answers required'
            }), 400
        
        # Find latest screening session
        screening_session_result = db.session.execute(
            text("""
                SELECT TOP 1 Session_Number, Result_ID
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid 
                AND Is_Combined = 0
                ORDER BY Date_Taken DESC, Session_Number DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if screening_session_result:
            session_number = screening_session_result[0]
            screening_result_id = screening_session_result[1]
        else:
            session_number = get_next_session_number(arid_no)
            screening_result_id = None
        
        # DYNAMIC: Calculate scores based on each question's actual option scale
        category_scores = {
            'Stress': {'total': 0, 'max': 0, 'count': 0},
            'Anxiety': {'total': 0, 'max': 0, 'count': 0},
            'Depression': {'total': 0, 'max': 0, 'count': 0}
        }
        
        specific_issues = {}
        
        for ans in answers:
            qid = ans.get('question_id')
            value = ans.get('response_value', 0)  # This is the numeric value (0-4)
            question_weight = ans.get('weight', 1.0)
            
            # Get question details including options
            result = db.session.execute(
                text("""
                    SELECT c.Category_Name, q.Question_Text, q.Target_Disease,
                           q.Sub_Category_ID, sc.Issue_Name as Sub_Category_Name,
                           q.Question_Weight, q.Options_JSON
                    FROM Question_Bank q
                    JOIN Categories c ON q.Category_ID = c.Category_ID
                    LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
                    WHERE q.Question_ID = :qid
                """),
                {'qid': qid}
            ).fetchone()
            
            if result:
                db_weight = float(result[5]) if result[5] is not None else 1.0
                options_json = result[6]
                weight = question_weight if question_weight != 1.0 else db_weight
                
                # DYNAMIC: Get max value from actual options
                opt_config = get_option_config(options_json)
                max_val = opt_config['max']
                
                category_name = result[0]
                question_text = result[1]
                target_disease = result[2] if result[2] else ''
                sub_cat_id = result[3]
                sub_cat_name = result[4] if result[4] else sub_cat_id
                
                # DYNAMIC: Calculate weighted score and max possible
                weighted_score = value * weight
                max_possible = max_val * weight
                
                # Determine category by target disease
                target_lower = target_disease.lower()
                category = None
                
                if 'stress' in target_lower:
                    category = 'Stress'
                elif 'anxiety' in target_lower:
                    category = 'Anxiety'
                elif 'depression' in target_lower:
                    category = 'Depression'
                else:
                    text_lower = question_text.lower()
                    if any(x in text_lower for x in ['anxiety', 'panic', 'nervous', 'worry', 'fear']):
                        category = 'Anxiety'
                    elif any(x in text_lower for x in ['depression', 'sad', 'hopeless', 'empty', 'suicide']):
                        category = 'Depression'
                    else:
                        category = 'Stress'
                
                if category in category_scores:
                    category_scores[category]['total'] += weighted_score
                    category_scores[category]['max'] += max_possible
                    category_scores[category]['count'] += 1
                
                # Track high-value answers for specific issues
                # DYNAMIC: threshold is upper half of scale
                threshold_val = max_val * 0.6  # 60% of max
                if value >= threshold_val:
                    if sub_cat_name not in specific_issues:
                        specific_issues[sub_cat_name] = 0
                    specific_issues[sub_cat_name] += weighted_score
        
        print(f"[DEBUG] Category scores: {category_scores}")
        
        # DYNAMIC: Calculate percentages based on actual max values
        final_percentages = {}
        for cat in ['Stress', 'Anxiety', 'Depression']:
            if category_scores[cat]['max'] > 0:
                pct = (category_scores[cat]['total'] / category_scores[cat]['max']) * 100
                final_percentages[cat] = min(round(pct, 1), 100.0)  # Cap at 100%
            else:
                final_percentages[cat] = 0.0
        
        print(f"[DEBUG] Final percentages: {final_percentages}")
        
        # Get screening percentages
        screening_percentages = {
            'Stress': 0.0, 'Anxiety': 0.0, 'Depression': 0.0
        }
        
        if screening_result and 'percentages' in screening_result:
            screening_percentages['Stress'] = float(screening_result['percentages'].get('Stress', 0) or 0)
            screening_percentages['Anxiety'] = float(screening_result['percentages'].get('Anxiety', 0) or 0)
            screening_percentages['Depression'] = float(screening_result['percentages'].get('Depression', 0) or 0)
        
        # Determine severity
        severity = {}
        for cat, pct in final_percentages.items():
            if pct < 33:
                severity[cat] = 'Low'
            elif pct < 66:
                severity[cat] = 'Moderate'
            else:
                severity[cat] = 'High'
        
        max_pct = max(final_percentages.values()) if final_percentages else 0
        if max_pct < 33:
            overall_level = 'Low'
        elif max_pct < 66:
            overall_level = 'Moderate'
        else:
            overall_level = 'High'
        
        top_issues = sorted(specific_issues.items(), key=lambda x: x[1], reverse=True)[:3]
        top_issue_names = [issue[0] for issue in top_issues]
        
        # Save responses
        try:
            for ans in answers:
                qid = ans.get('question_id')
                value = ans.get('response_value', 0)
                
                db.session.execute(
                    text("""
                        INSERT INTO Student_Responses 
                        (Student_Arid_No, Question_ID, Selected_Option, Score_Generated, 
                         Response_Date, Session_Number)
                        VALUES (:arid, :qid, :selected, :score, GETDATE(), :session)
                    """),
                    {
                        'arid': arid_no,
                        'qid': qid,
                        'selected': str(value),
                        'score': value,
                        'session': session_number
                    }
                )
            db.session.commit()
            print(f"[DeepDive] Saved {len(answers)} responses for Session {session_number}")
        except Exception as response_error:
            db.session.rollback()
            print(f"[Response Save Error] {response_error}")
        
        # Update diagnosis
        result_id = None
        try:
            if screening_result_id:
                db.session.execute(
                    text("""
                        UPDATE Diagnosis_Results 
                        SET Is_Combined = 1,
                            Total_Stress_Score = :final_stress,
                            Total_Anxiety_Score = :final_anxiety,
                            Total_Depression_Score = :final_depression,
                            Dominant_Issue_Category = :dominant,
                            Severity_Label = :severity,
                            DeepDive_Stress_Percent = :final_stress,
                            DeepDive_Anxiety_Percent = :final_anxiety,
                            DeepDive_Depression_Percent = :final_depression,
                            Final_Stress_Percent = :final_stress,
                            Final_Anxiety_Percent = :final_anxiety,
                            Final_Depression_Percent = :final_depression
                        WHERE Result_ID = :result_id
                    """),
                    {
                        'result_id': screening_result_id,
                        'final_stress': int(final_percentages['Stress']),
                        'final_anxiety': int(final_percentages['Anxiety']),
                        'final_depression': int(final_percentages['Depression']),
                        'dominant': ', '.join(top_issue_names) if top_issue_names else 'General',
                        'severity': overall_level,
                    }
                )
                db.session.commit()
                result_id = screening_result_id
            else:
                db.session.execute(
                    text("""
                        INSERT INTO Diagnosis_Results 
                        (Student_Arid_No, Date_Taken, 
                         Total_Stress_Score, Total_Anxiety_Score, Total_Depression_Score,
                         Dominant_Issue_Category, Severity_Label,
                         Screening_Stress_Percent, Screening_Anxiety_Percent, Screening_Depression_Percent,
                         DeepDive_Stress_Percent, DeepDive_Anxiety_Percent, DeepDive_Depression_Percent,
                         Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent,
                         Is_Combined, Session_Number)
                        VALUES (:arid, GETDATE(), 
                                :final_stress, :final_anxiety, :final_depression,
                                :dominant, :severity,
                                :screen_stress, :screen_anxiety, :screen_depression,
                                :final_stress, :final_anxiety, :final_depression,
                                :final_stress, :final_anxiety, :final_depression,
                                1, :session)
                    """),
                    {
                        'arid': arid_no,
                        'final_stress': int(final_percentages['Stress']),
                        'final_anxiety': int(final_percentages['Anxiety']),
                        'final_depression': int(final_percentages['Depression']),
                        'dominant': ', '.join(top_issue_names) if top_issue_names else 'General',
                        'severity': overall_level,
                        'screen_stress': screening_percentages['Stress'],
                        'screen_anxiety': screening_percentages['Anxiety'],
                        'screen_depression': screening_percentages['Depression'],
                        'session': session_number
                    }
                )
                db.session.commit()
                
                result = db.session.execute(
                    text("""
                        SELECT TOP 1 Result_ID 
                        FROM Diagnosis_Results 
                        WHERE Student_Arid_No = :arid AND Session_Number = :session
                        ORDER BY Result_ID DESC
                    """),
                    {'arid': arid_no, 'session': session_number}
                ).fetchone()
                
                if result:
                    result_id = result[0]
                
        except Exception as save_error:
            db.session.rollback()
            print(f"[Save Error] {save_error}")
            import traceback
            print(traceback.format_exc())
        
        # Auto-assign remedies
        assigned_remedies = []
        if result_id:
            try:
                existing = db.session.execute(
                    text("SELECT COUNT(*) FROM Student_Remedy_Assignment WHERE Result_ID = :result_id"),
                    {'result_id': result_id}
                ).fetchone()
                
                if not existing or existing[0] == 0:
                    dominant_condition = 'Stress'
                    max_val = max(final_percentages.values())
                    if max_val == final_percentages['Anxiety']:
                        dominant_condition = 'Anxiety'
                    elif max_val == final_percentages['Depression']:
                        dominant_condition = 'Depression'
                    
                    keyword_map = {
                        'cyber': 'Anxiety', 'blackmail': 'Anxiety', 'stalk': 'Anxiety',
                        'discrimination': 'Depression', 'safety': 'Anxiety', 'security': 'Anxiety',
                        'harass': 'Anxiety', 'bully': 'Anxiety', 'theft': 'Anxiety',
                        'family': 'Stress', 'financial': 'Stress', 'academic': 'Stress',
                        'career': 'Anxiety', 'relationship': 'Depression', 'lonely': 'Depression',
                        'addiction': 'Depression', 'health': 'Stress', 'sleep': 'Stress',
                        'confidence': 'Depression', 'esteem': 'Depression', 'guilt': 'Depression',
                        'comparison': 'Depression', 'disinterest': 'Depression', 'wrong degree': 'Depression'
                    }
                    
                    assigned_count = 0
                    
                    for issue in top_issue_names:
                        matched_condition = None
                        issue_lower = issue.lower()
                        for keyword, condition in keyword_map.items():
                            if keyword in issue_lower:
                                matched_condition = condition
                                break
                        
                        if not matched_condition:
                            matched_condition = dominant_condition
                        
                        remedies = db.session.execute(
                            text("""
                                SELECT TOP 2 Remedy_ID, Title 
                                FROM Remedy_Library 
                                WHERE Target_Disease = :condition
                                AND (Target_Severity = :severity OR Target_Severity = 'All' OR Target_Severity IS NULL)
                                AND Is_Active = 1
                                ORDER BY Remedy_ID
                            """),
                            {'condition': matched_condition, 'severity': overall_level}
                        ).fetchall()
                        
                        for remedy in remedies:
                            try:
                                db.session.execute(
                                    text("""
                                        INSERT INTO Student_Remedy_Assignment 
                                        (Result_ID, Remedy_ID, Status, Date_Assigned, Notes)
                                        VALUES (:result_id, :remedy_id, 'Pending', GETDATE(), :notes)
                                    """),
                                    {
                                        'result_id': result_id,
                                        'remedy_id': remedy[0],
                                        'notes': f'Auto-assigned for: {issue} ({matched_condition})'
                                    }
                                )
                                db.session.commit()
                                
                                assigned_remedies.append({
                                    'remedy_id': remedy[0],
                                    'title': remedy[1],
                                    'issue': issue
                                })
                                assigned_count += 1
                            except Exception as e:
                                db.session.rollback()
                    
                    if assigned_count == 0:
                        general_remedies = db.session.execute(
                            text("""
                                SELECT TOP 3 Remedy_ID, Title 
                                FROM Remedy_Library 
                                WHERE Target_Disease = :condition
                                AND Is_Active = 1
                                ORDER BY Remedy_ID
                            """),
                            {'condition': dominant_condition}
                        ).fetchall()
                        
                        for remedy in general_remedies:
                            try:
                                db.session.execute(
                                    text("""
                                        INSERT INTO Student_Remedy_Assignment 
                                        (Result_ID, Remedy_ID, Status, Date_Assigned, Notes)
                                        VALUES (:result_id, :remedy_id, 'Pending', GETDATE(), 'General remedy')
                                    """),
                                    {'result_id': result_id, 'remedy_id': remedy[0]}
                                )
                                db.session.commit()
                                
                                assigned_remedies.append({
                                    'remedy_id': remedy[0],
                                    'title': remedy[1],
                                    'issue': f'General {dominant_condition}'
                                })
                            except Exception as e:
                                db.session.rollback()
                
            except Exception as e:
                print(f"[Auto Assign ERROR] {e}")
                import traceback
                traceback.print_exc()
        
        return jsonify({
            'success': True,
            'is_final_diagnosis': True,
            'session_number': session_number,
            'methodology': 'Dynamic Adaptive Deep Dive (Database-Driven)',
            'assessment_type': 'Targeted Evaluation',
            'screening_reference': screening_percentages,
            'deepdive_percentages': final_percentages,
            'final_percentages': final_percentages,
            'percentages': final_percentages,
            'severity': severity,
            'overall_level': overall_level,
            'overall_score': int(max_pct),
            'specific_issues_identified': top_issue_names,
            'total_questions_analyzed': len(answers),
            'questions_answered': len(answers),
            'adaptive_mode': is_adaptive,
            'is_restricted': True,
            'remedies_assigned': len(assigned_remedies),
            'message': f'Assessment complete: {overall_level} Risk (Session {session_number})'
        })
        
    except Exception as e:
        import traceback
        print(f"[Submit Error] {traceback.format_exc()}")
        return jsonify({
            'success': False,
            'message': str(e)
        }), 500

# ============================================================================
# GENERAL SCREENING - DYNAMIC
# ============================================================================

@questions_bp.route('/questions/general', methods=['GET'])
def get_general_questions():
    """Fetch ALL General Screening Questions dynamically"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    q.Question_ID, 
                    q.Question_Text, 
                    c.Category_Name,
                    q.Target_Disease,
                    q.Options_JSON,
                    q.Question_Weight,
                    q.Is_Critical
                FROM Question_Bank q
                JOIN Categories c ON q.Category_ID = c.Category_ID
                WHERE q.Question_Type = 'Screening'
                AND q.Sub_Category_ID IS NULL
                AND q.Is_Active = 1
                ORDER BY q.Category_ID ASC, q.Question_ID ASC
            """)
        )
        
        questions = []
        for row in result:
            opt_config = get_option_config(row[4])
            questions.append({
                'id': int(row[0]),
                'text': str(row[1]),
                'category': str(row[2]),
                'sub_category': str(row[3]) if row[3] else 'General',
                'options': row[4],  # Send raw options to frontend
                'option_config': opt_config,  # DYNAMIC: Parsed config
                'weight': float(row[5]) if row[5] is not None else 1.0,
                'is_critical': bool(row[6]) if row[6] is not None else False
            })
        
        return jsonify({
            'success': True,
            'count': len(questions),
            'questions': questions
        })
        
    except Exception as e:
        import traceback
        print(f"[General Questions Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@questions_bp.route('/submit-screening', methods=['POST'])
def submit_screening():
    """Submit General Screening answers - DYNAMIC scoring"""
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        answers = data.get('answers', [])
        
        if not arid_no:
            return jsonify({'success': False, 'message': 'ARID required'}), 400
        
        # Get expected count dynamically
        expected_count = db.session.execute(
            text("""
                SELECT COUNT(*) FROM Question_Bank 
                WHERE Question_Type = 'Screening' 
                AND Sub_Category_ID IS NULL 
                AND Is_Active = 1
            """)
        ).fetchone()[0]
        
        if len(answers) < expected_count:
            return jsonify({
                'success': False, 
                'message': f'Answer all {expected_count} questions. Received: {len(answers)}'
            }), 400
        
        session_number = get_next_session_number(arid_no)
        print(f"[SESSION] Screening - Session {session_number} for {arid_no}")
        
        result = calculate_screening_diagnosis(arid_no, answers, session_number)
        return jsonify(result)
        
    except Exception as e:
        import traceback
        print(f"[Screening Submit Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

def calculate_screening_diagnosis(arid_no, answers, session_number):
    """Calculate initial screening diagnosis - FIXED for mixed option scales"""
    try:
        category_scores = {
            'Stress': {'total': 0, 'max': 0, 'count': 0},
            'Anxiety': {'total': 0, 'max': 0, 'count': 0},
            'Depression': {'total': 0, 'max': 0, 'count': 0}
        }
        
        domain_scores = {}
        
        for ans in answers:
            qid = ans.get('question_id')
            response_value = ans.get('response_value', 0)
            
            result = db.session.execute(
                text("""
                    SELECT c.Category_Name, q.Question_Text, q.Target_Disease, 
                           q.Options_JSON, q.Question_Weight
                    FROM Question_Bank q
                    JOIN Categories c ON q.Category_ID = c.Category_ID
                    WHERE q.Question_ID = :qid
                """),
                {'qid': qid}
            ).fetchone()
            
            if result:
                category_name = result[0]
                question_text = result[1]
                target_disease = result[2] if result[2] else 'Stress'
                options_json = result[3]
                weight = float(result[4]) if result[4] is not None else 1.0
                
                # ===================================================================
                # CRITICAL FIX: Get ACTUAL max value from this question's options
                # ===================================================================
                opt_config = get_option_config(options_json)
                actual_max = opt_config['max']  # This is 1 for Boolean, 4 for MCQ, etc.
                
                score = float(response_value)
                
                # Calculate weighted score using ACTUAL max
                weighted_score = score * weight
                max_possible = actual_max * weight  # NOT hardcoded 4 or 10!
                
                print(f"[Screening Debug] Q{qid}: score={score}, max={actual_max}, "
                      f"weight={weight}, weighted={weighted_score}, max_possible={max_possible}")
                
                # Categorize by target disease
                target_lower = target_disease.lower()
                category = None
                
                if 'stress' in target_lower:
                    category = 'Stress'
                elif 'anxiety' in target_lower:
                    category = 'Anxiety'
                elif 'depression' in target_lower:
                    category = 'Depression'
                else:
                    # Infer from question text
                    text_lower = question_text.lower()
                    if any(x in text_lower for x in ['anxiety', 'panic', 'nervous', 'worry', 'fear', 'scared']):
                        category = 'Anxiety'
                    elif any(x in text_lower for x in ['depression', 'sad', 'hopeless', 'empty', 'suicide']):
                        category = 'Depression'
                    else:
                        category = 'Stress'
                
                if category in category_scores:
                    category_scores[category]['total'] += weighted_score
                    category_scores[category]['max'] += max_possible
                    category_scores[category]['count'] += 1
                
                # Track high responses for domain analysis (60% of actual max)
                threshold = actual_max * 0.6
                if score >= threshold:
                    specific_domain = analyze_question_domain(question_text)
                    if specific_domain not in domain_scores:
                        domain_scores[specific_domain] = 0
                    domain_scores[specific_domain] += score
        
        # ===================================================================
        # FIXED: Calculate percentages using actual totals
        # ===================================================================
        print(f"[Screening Debug] Final scores: {category_scores}")
        
        screening_percentages = {}
        for cat in ['Stress', 'Anxiety', 'Depression']:
            if category_scores[cat]['max'] > 0:
                # Convert to percentage: (total / max_possible) * 100
                raw_pct = (category_scores[cat]['total'] / category_scores[cat]['max']) * 100
                screening_percentages[cat] = min(round(raw_pct, 1), 100.0)
            else:
                screening_percentages[cat] = 0.0
        
        print(f"[Screening Debug] Final percentages: {screening_percentages}")
        
        # Determine severity
        severity = {}
        for cat, pct in screening_percentages.items():
            if pct < 33.3:
                severity[cat] = 'Low'
            elif pct < 66.7:
                severity[cat] = 'Moderate'
            else:
                severity[cat] = 'High'
        
        max_percentage = max(screening_percentages.values()) if screening_percentages else 0
        if max_percentage < 33.3:
            overall_level = 'Low'
        elif max_percentage < 66.7:
            overall_level = 'Moderate'
        else:
            overall_level = 'High'
        
        # Get reasons from domain analysis
        if domain_scores:
            sorted_domains = sorted(domain_scores.items(), key=lambda x: x[1], reverse=True)
            top_reasons = [domain for domain, score in sorted_domains[:3]]
        else:
            top_reasons = ['Wellbeing Maintained']
        
        # Save responses
        try:
            for ans in answers:
                qid = ans.get('question_id')
                response_value = ans.get('response_value', 0)
                
                db.session.execute(
                    text("""
                        INSERT INTO Student_Responses 
                        (Student_Arid_No, Question_ID, Selected_Option, Score_Generated, 
                         Response_Date, Session_Number)
                        VALUES (:arid, :qid, :selected, :score, GETDATE(), :session)
                    """),
                    {
                        'arid': arid_no,
                        'qid': qid,
                        'selected': str(response_value),
                        'score': response_value,
                        'session': session_number
                    }
                )
            db.session.commit()
            print(f"[Screening] Saved {len(answers)} responses for Session {session_number}")
        except Exception as response_error:
            db.session.rollback()
            print(f"[Screening Response Error] {response_error}")
        
        # Save diagnosis
        try:
            db.session.execute(
                text("""
                    INSERT INTO Diagnosis_Results 
                    (Student_Arid_No, Date_Taken, 
                     Total_Stress_Score, Total_Anxiety_Score, Total_Depression_Score,
                     Dominant_Issue_Category, Severity_Label,
                     Screening_Stress_Percent, Screening_Anxiety_Percent, Screening_Depression_Percent,
                     Is_Combined, Session_Number)
                    VALUES (:arid, GETDATE(), 
                            :stress_score, :anxiety_score, :depression_score,
                            :dominant, :severity,
                            :screen_stress, :screen_anxiety, :screen_depression,
                            0, :session)
                """),
                {
                    'arid': arid_no,
                    'stress_score': int(screening_percentages.get('Stress', 0)),
                    'anxiety_score': int(screening_percentages.get('Anxiety', 0)),
                    'depression_score': int(screening_percentages.get('Depression', 0)),
                    'dominant': ', '.join(top_reasons),
                    'severity': overall_level,
                    'screen_stress': screening_percentages['Stress'],
                    'screen_anxiety': screening_percentages['Anxiety'],
                    'screen_depression': screening_percentages['Depression'],
                    'session': session_number
                }
            )
            db.session.commit()
            print(f"[Screening] Saved diagnosis for {arid_no} Session {session_number}")
        except Exception as save_error:
            db.session.rollback()
            print(f"[DB Error] {save_error}")
            import traceback
            print(traceback.format_exc())
        
        return {
            'success': True,
            'is_screening': True,
            'session_number': session_number,
            'percentages': screening_percentages,
            'severity': severity,
            'reasons': top_reasons,
            'overall_level': overall_level,
            'overall_score': int(max_percentage),
            'requires_deepdive': overall_level in ['Moderate', 'High'],
            'message': f'Initial screening complete: {overall_level} Risk (Session {session_number})'
        }
        
    except Exception as e:
        import traceback
        return {'success': False, 'message': str(e)}

# ============================================================================
# RESULTS - Unchanged logic, dynamic data handling
# ============================================================================

@questions_bp.route('/results/final/<arid_no>', methods=['GET'])
def get_final_results(arid_no):
    """Get student's final comprehensive results"""
    try:
        result = db.session.execute(
            text("""
                SELECT TOP 1 
                    Total_Stress_Score,
                    Total_Anxiety_Score,
                    Total_Depression_Score,
                    Dominant_Issue_Category,
                    Severity_Label,
                    Date_Taken,
                    Screening_Stress_Percent,
                    Screening_Anxiety_Percent,
                    Screening_Depression_Percent,
                    DeepDive_Stress_Percent,
                    DeepDive_Anxiety_Percent,
                    DeepDive_Depression_Percent,
                    Final_Stress_Percent,
                    Final_Anxiety_Percent,
                    Final_Depression_Percent,
                    Is_Combined,
                    Session_Number
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY 
                    Is_Combined DESC,
                    Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'No results found'}), 404
        
        (total_stress, total_anxiety, total_depression,
         dominant_issues, severity_label, date_taken,
         screen_stress, screen_anxiety, screen_depression,
         deep_stress, deep_anxiety, deep_depression,
         final_stress, final_anxiety, final_depression,
         is_combined, session_number) = result
        
        is_combined = bool(is_combined) if is_combined else False
        
        if is_combined:
            display_percentages = {
                'Stress': float(final_stress) if final_stress is not None else 0.0,
                'Anxiety': float(final_anxiety) if final_anxiety is not None else 0.0,
                'Depression': float(final_depression) if final_depression is not None else 0.0
            }
            deepdive_percentages = {
                'Stress': float(deep_stress) if deep_stress is not None else 0.0,
                'Anxiety': float(deep_anxiety) if deep_anxiety is not None else 0.0,
                'Depression': float(deep_depression) if deep_depression is not None else 0.0
            }
        else:
            display_percentages = {
                'Stress': float(screen_stress) if screen_stress is not None else float(total_stress or 0),
                'Anxiety': float(screen_anxiety) if screen_anxiety is not None else float(total_anxiety or 0),
                'Depression': float(screen_depression) if screen_depression is not None else float(total_depression or 0)
            }
            deepdive_percentages = None
        
        max_percent = max(display_percentages.values())
        if max_percent >= 70:
            overall_level = "High"
        elif max_percent >= 40:
            overall_level = "Moderate"
        else:
            overall_level = "Low"
        
        return jsonify({
            'success': True,
            'is_final_diagnosis': is_combined,
            'session_number': session_number,
            'overall_level': overall_level,
            'overall_score': int(max_percent),
            'percentages': display_percentages,
            'deepdive_percentages': deepdive_percentages,
            'final_results': {
                'stress': display_percentages['Stress'],
                'anxiety': display_percentages['Anxiety'],
                'depression': display_percentages['Depression'],
                'dominant_issues': dominant_issues.split(', ') if dominant_issues else [],
                'severity': severity_label,
                'date': date_taken.strftime('%Y-%m-%d %H:%M') if date_taken else None,
                'session': session_number,
                'methodology': 'Dynamic Adaptive Deep Dive (Database-Driven)'
            }
        })
        
    except Exception as e:
        import traceback
        print(f"[Results Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@questions_bp.route('/student/sessions/<arid_no>', methods=['GET'])
def get_student_sessions(arid_no):
    """Get all assessment sessions for a student"""
    try:
        sessions = db.session.execute(
            text("""
                SELECT DISTINCT
                    Session_Number,
                    MAX(Date_Taken) as Session_Date,
                    MAX(CASE WHEN Is_Combined = 1 THEN Final_Stress_Percent ELSE Screening_Stress_Percent END) as Stress,
                    MAX(CASE WHEN Is_Combined = 1 THEN Final_Anxiety_Percent ELSE Screening_Anxiety_Percent END) as Anxiety,
                    MAX(CASE WHEN Is_Combined = 1 THEN Final_Depression_Percent ELSE Screening_Depression_Percent END) as Depression,
                    MAX(CASE WHEN Is_Combined = 1 THEN Severity_Label ELSE Severity_Label END) as Severity,
                    MAX(CASE WHEN Is_Combined = 1 THEN Dominant_Issue_Category ELSE Dominant_Issue_Category END) as Issues,
                    MAX(CAST(Is_Combined AS INT)) as Is_Completed
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                GROUP BY Session_Number
                ORDER BY Session_Number DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        session_list = []
        for row in sessions:
            session_num = row[0]
            is_completed = bool(row[7])
            
            stress = float(row[2]) if row[2] else 0.0
            anxiety = float(row[3]) if row[3] else 0.0
            depression = float(row[4]) if row[4] else 0.0
            max_pct = max(stress, anxiety, depression)
            
            if max_pct >= 70:
                severity = 'High'
            elif max_pct >= 40:
                severity = 'Moderate'
            else:
                severity = 'Low'
            
            session_list.append({
                'session_number': session_num,
                'date': row[1].strftime('%Y-%m-%d %H:%M') if row[1] else None,
                'stress_percent': stress,
                'anxiety_percent': anxiety,
                'depression_percent': depression,
                'severity': severity,
                'dominant_issues': row[6].split(', ') if row[6] else [],
                'is_completed': is_completed,
                'status': 'Completed' if is_completed else 'Screening Only'
            })
        
        next_session = get_next_session_number(arid_no)
        
        return jsonify({
            'success': True,
            'sessions': session_list,
            'total_sessions': len(session_list),
            'next_session': next_session,
            'can_take_test': True
        })
        
    except Exception as e:
        import traceback
        print(f"[Sessions Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@questions_bp.route('/student/session-details/<arid_no>/<int:session_number>', methods=['GET'])
def get_session_details(arid_no, session_number):
    """Get full result with DeepDive Q&A for a specific session"""
    try:
        diagnosis = db.session.execute(
            text("""
                SELECT TOP 1
                    Total_Stress_Score,
                    Total_Anxiety_Score,
                    Total_Depression_Score,
                    Dominant_Issue_Category,
                    Severity_Label,
                    Date_Taken,
                    Final_Stress_Percent,
                    Final_Anxiety_Percent,
                    Final_Depression_Percent,
                    Is_Combined
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid AND Session_Number = :session
                ORDER BY Is_Combined DESC, Date_Taken DESC
            """),
            {'arid': arid_no, 'session': session_number}
        ).fetchone()
        
        if not diagnosis:
            return jsonify({'success': False, 'message': 'Session not found'}), 404
        
        is_completed = bool(diagnosis[9])
        
        result_data = {
            'session_number': session_number,
            'date': diagnosis[5].strftime('%Y-%m-%d %H:%M') if diagnosis[5] else None,
            'is_completed': is_completed,
            'severity': diagnosis[4],
            'dominant_issues': diagnosis[3].split(', ') if diagnosis[3] else [],
            'percentages': {
                'Stress': float(diagnosis[6]) if diagnosis[6] else float(diagnosis[0] or 0),
                'Anxiety': float(diagnosis[7]) if diagnosis[7] else float(diagnosis[1] or 0),
                'Depression': float(diagnosis[8]) if diagnosis[8] else float(diagnosis[2] or 0),
            }
        }
        
        deepdive = db.session.execute(
            text("""
                SELECT 
                    qb.Question_Text,
                    sr.Score_Generated as Response_Value,
                    qb.Target_Disease,
                    sr.Response_Date as Date_Responded,
                    qb.Sub_Category_ID,
                    sc.Issue_Name as Category_Name,
                    qb.Options_JSON
                FROM Student_Responses sr
                LEFT JOIN Question_Bank qb ON sr.Question_ID = qb.Question_ID
                LEFT JOIN Sub_Categories sc ON qb.Sub_Category_ID = sc.Sub_Category_ID
                WHERE sr.Student_Arid_No = :arid 
                AND sr.Session_Number = :session
                ORDER BY sr.Response_ID
            """),
            {'arid': arid_no, 'session': session_number}
        ).fetchall()
        
        deepdive_list = []
        for row in deepdive:
            opt_config = get_option_config(row[6])
            response_val = row[1] if row[1] is not None else 0
            
            # Find label for this response value
            response_label = 'Unknown'
            for i, val in enumerate(opt_config['values']):
                if val == response_val:
                    response_label = opt_config['labels'][i]
                    break
            
            deepdive_list.append({
                'question': row[0] if row[0] else 'Question not available',
                'answer_value': response_val,
                'answer_label': response_label,
                'category': row[2] if row[2] else 'General',
                'sub_category': row[4],
                'category_name': row[5] if row[5] else row[4],
                'date': row[3].strftime('%Y-%m-%d %H:%M') if row[3] else None
            })
        
        return jsonify({
            'success': True,
            'result': result_data,
            'deepdive': {
                'count': len(deepdive_list),
                'responses': deepdive_list
            }
        })
        
    except Exception as e:
        import traceback
        print(f"[Session Details Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ============================================================================
# NEW: QUESTION WEIGHT MANAGEMENT ROUTES
# Added for Professional Dashboard - Question Weight Editor
# ============================================================================
@questions_bp.route('/questions/weights', methods=['GET'])
def get_all_question_weights():
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    q.Question_ID,
                    q.Question_Type,
                    q.Category_ID,              -- ✅ Actual numeric ID
                    c.Category_Name,             -- ✅ Category name separately
                    q.Sub_Category_ID,
                    q.Question_Text,
                    q.Input_Type,
                    q.Target_Disease,
                    q.Options_JSON,
                    q.Is_Active,
                    q.Question_Weight,
                    q.Parent_Question_ID,
                    q.Trigger_Option,
                    q.Question_Level,
                    q.Is_Critical,
                    q.Max_Depth,
                    sc.Issue_Name as Sub_Category_Name
                FROM Question_Bank q
                LEFT JOIN Categories c ON q.Category_ID = c.Category_ID
                LEFT JOIN Sub_Categories sc ON q.Sub_Category_ID = sc.Sub_Category_ID
                WHERE q.Is_Active = 1
                ORDER BY q.Category_ID, q.Sub_Category_ID, q.Question_ID
            """)
        )
        
        columns = [
            'Question_ID', 'Question_Type', 'Category_ID', 'Category_Name',
            'Sub_Category_ID', 'Question_Text', 'Input_Type', 'Target_Disease',
            'Options_JSON', 'Is_Active', 'Question_Weight', 'Parent_Question_ID',
            'Trigger_Option', 'Question_Level', 'Is_Critical', 'Max_Depth',
            'Sub_Category_Name'
        ]
        
        questions = []
        for row in result:
            row_dict = {}
            for i, col in enumerate(columns):
                val = row[i] if i < len(row) else None
                if hasattr(val, 'isoformat'):
                    val = val.isoformat()
                row_dict[col] = val
            questions.append(row_dict)
        
        return jsonify({
            'success': True,
            'count': len(questions),
            'questions': questions
        })
        
    except Exception as e:
        import traceback
        print(f"[Get Weights Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@questions_bp.route('/questions/<int:question_id>/weight', methods=['PUT'])
def update_single_weight(question_id):
    """
    Update weight for a single question.
    Body: {"question_weight": 2.5}
    """
    try:
        data = request.get_json()
        new_weight = data.get('question_weight')
        
        if new_weight is None:
            return jsonify({
                'success': False, 
                'message': 'question_weight is required'
            }), 400
        
        # Validate weight is a number
        try:
            weight_val = float(new_weight)
        except (ValueError, TypeError):
            return jsonify({
                'success': False,
                'message': 'question_weight must be a valid number'
            }), 400
        
        # Update in database
        result = db.session.execute(
            text("""
                UPDATE Question_Bank
                SET Question_Weight = :weight
                WHERE Question_ID = :qid
            """),
            {'weight': weight_val, 'qid': question_id}
        )
        db.session.commit()
        
        # Check if row was updated
        if result.rowcount == 0:
            return jsonify({
                'success': False,
                'message': f'Question {question_id} not found'
            }), 404
        
        return jsonify({
            'success': True,
            'message': f'Question {question_id} weight updated to {weight_val}',
            'question_id': question_id,
            'new_weight': weight_val
        })
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Update Weight Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@questions_bp.route('/questions/batch-update-weights', methods=['PUT'])
def batch_update_weights():
    """
    Batch update multiple question weights.
    Body: {
        "updates": [
            {"question_id": 1, "question_weight": 2.0},
            {"question_id": 2, "question_weight": 1.5}
        ]
    }
    """
    try:
        data = request.get_json()
        updates = data.get('updates', [])
        
        if not updates:
            return jsonify({
                'success': False,
                'message': 'No updates provided. Expected: {"updates": [...]}'
            }), 400
        
        updated_count = 0
        failed_updates = []
        
        for update in updates:
            qid = update.get('question_id')
            weight = update.get('question_weight')
            
            if qid is None or weight is None:
                failed_updates.append({
                    'question_id': qid,
                    'error': 'Missing question_id or question_weight'
                })
                continue
            
            try:
                weight_val = float(weight)
            except (ValueError, TypeError):
                failed_updates.append({
                    'question_id': qid,
                    'error': f'Invalid weight value: {weight}'
                })
                continue
            
            try:
                result = db.session.execute(
                    text("""
                        UPDATE Question_Bank
                        SET Question_Weight = :weight
                        WHERE Question_ID = :qid
                    """),
                    {'weight': weight_val, 'qid': qid}
                )
                updated_count += result.rowcount
                
            except Exception as inner_e:
                failed_updates.append({
                    'question_id': qid,
                    'error': str(inner_e)
                })
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'{updated_count} question(s) updated successfully',
            'updated_count': updated_count,
            'failed_count': len(failed_updates),
            'failed_updates': failed_updates if failed_updates else None
        })
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Batch Update Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@questions_bp.route('/questions/weights/stats', methods=['GET'])
def get_weight_stats():
    """
    Get statistics about question weights distribution.
    Useful for dashboard overview.
    """
    try:
        # Get count by question type
        type_stats = db.session.execute(
            text("""
                SELECT 
                    Question_Type,
                    COUNT(*) as total,
                    AVG(Question_Weight) as avg_weight,
                    MIN(Question_Weight) as min_weight,
                    MAX(Question_Weight) as max_weight
                FROM Question_Bank
                WHERE Is_Active = 1
                GROUP BY Question_Type
            """)
        ).fetchall()
        
        # Get count by category
        category_stats = db.session.execute(
            text("""
                SELECT 
                    c.Category_Name,
                    COUNT(*) as total,
                    AVG(q.Question_Weight) as avg_weight
                FROM Question_Bank q
                JOIN Categories c ON q.Category_ID = c.Category_ID
                WHERE q.Is_Active = 1
                GROUP BY c.Category_Name
                ORDER BY c.Category_Name
            """)
        ).fetchall()
        
        # Total questions
        total_result = db.session.execute(
            text("""
                SELECT COUNT(*), AVG(Question_Weight)
                FROM Question_Bank
                WHERE Is_Active = 1
            """)
        ).fetchone()
        
        return jsonify({
            'success': True,
            'overall': {
                'total_questions': int(total_result[0]) if total_result else 0,
                'average_weight': round(float(total_result[1]), 2) if total_result and total_result[1] else 0
            },
            'by_type': [
                {
                    'type': row[0],
                    'count': int(row[1]),
                    'avg_weight': round(float(row[2]), 2) if row[2] else 0,
                    'min_weight': float(row[3]) if row[3] else 0,
                    'max_weight': float(row[4]) if row[4] else 0
                }
                for row in type_stats
            ],
            'by_category': [
                {
                    'category': row[0],
                    'count': int(row[1]),
                    'avg_weight': round(float(row[2]), 2) if row[2] else 0
                }
                for row in category_stats
            ]
        })
        
    except Exception as e:
        import traceback
        print(f"[Weight Stats Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@questions_bp.route('/questions/<int:question_id>/weight/history', methods=['GET'])
def get_weight_history(question_id):
    """
    Get weight change history for a question (if you have audit table).
    Optional - returns current weight if no history table exists.
    """
    try:
        # Get current weight
        result = db.session.execute(
            text("""
                SELECT Question_ID, Question_Text, Question_Weight, Last_Modified
                FROM Question_Bank
                WHERE Question_ID = :qid
            """),
            {'qid': question_id}
        ).fetchone()
        
        if not result:
            return jsonify({
                'success': False,
                'message': f'Question {question_id} not found'
            }), 404
        
        return jsonify({
            'success': True,
            'question_id': result[0],
            'question_text': result[1],
            'current_weight': float(result[2]) if result[2] else 1.0,
            'last_modified': result[3].isoformat() if hasattr(result[3], 'isoformat') else str(result[3]) if result[3] else None
        })
        
    except Exception as e:
        import traceback
        print(f"[Weight History Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500