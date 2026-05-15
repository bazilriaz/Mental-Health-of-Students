from flask import Blueprint, jsonify, request
from sqlalchemy import text
import json
import traceback
import sys
import os
from datetime import datetime, timedelta

# Add parent directory to path
current_dir = os.path.dirname(os.path.abspath(__file__))
parent_dir = os.path.dirname(current_dir)
if parent_dir not in sys.path:
    sys.path.insert(0, parent_dir)

try:
    from config import db
    print("[Dashboard] Imported db from config")
except ImportError as e:
    print(f"[Dashboard] Import error: {e}")
    db = None

dashboard_bp = Blueprint('dashboard', __name__)

def get_db():
    if db is None:
        raise Exception("Database not initialized")
    return db

def get_connection():
    """Helper function to get database connection"""
    database = get_db()
    return database.engine.raw_connection()


# ============================================
# FIXED: ISSUE NAME TO SUB-CATEGORY CODE MAPPING
# Mapped to ACTUAL codes existing in your Remedy_Library
# ============================================
ISSUE_NAME_TO_CODE = {
    # Academic Issues
    'Academic Pressure': 'AC-01',
    'Study Load': 'AC-08',
    'Exam Anxiety': 'AC-03',
    'Grades Performance': 'AC-04',
    'Academic': 'AC-01',
    'Coding Logic Issues': 'AC-08',
    'FYP Stress': 'AC-06',
    'Group Project Issues': 'AC-07',
    'LMS/Portal Issues': 'IA-02',
    'Attendance Issues': 'IA-01',
    'Grade Dispute': 'IA-04',
    'Public Speaking Fear': 'AC-10',
    'Career Confusion': 'CF-04',
    'Portfolio Building': 'CF-02',
    'Procrastination Paralysis': 'AC-03',  # NEW
    'Wellbeing Maintained': 'AC-01',  # NEW
    
    # Financial Issues
    'Financial Stress': 'FC-02',
    'Tuition Fees': 'FC-04',
    'Living Expenses': 'FC-06',
    'Financial': 'FC-02',
    'Financial Aid': 'FC-03',
    'Financial Guilt': 'FD-05',  # Note: This is actually family-related
    'Laptop Issues': 'FC-08',
    
    # Residential Issues
    'Hostel Issues': 'RE-02',
    'Roommate Issues': 'RE-02',
    'Internet Problems': 'RE-03',
    'Load Shedding': 'RE-06',
    'Back Pain': 'RE-07',
    'Abuse by Warden': 'RE-05',
    'Mess Food Issues': 'RE-01',
    'Cleaning Duties': 'RE-09',
    'Residential': 'RE-02',
    'Living Conditions': 'RE-02',  # NEW
    
    # Family Issues
    'Family Issues': 'FD-02',
    'Parental Pressure': 'FD-02',
    'Family': 'FD-02',
    'Location Tracking': 'FD-06',
    'Financial Guilt': 'FD-05',
    'Sibling Comparison': 'FD-01',
    'Family Expectations': 'FD-02',
    'Caregiver Burden (Sick Relative)': 'FD-02',  # NEW
    'Domestic Conflict / Parents Fighting': 'FD-02',  # NEW
    'Marriage Pressure': 'FD-02',  # NEW
    'Toxic Comparison (Cousins/Neighbors)': 'FD-01',  # NEW
    
    # Physical Health
    'Physical Health': 'PH-01',
    'Sleep Problems': 'PH-03',
    'Fatigue': 'PH-03',
    'Health': 'PH-01',
    'Exercise': 'PH-04',
    'Body Image': 'PH-05',
    'Hygiene Issues': 'PH-07',
    'Stomach Issues': 'PH-03',
    'Hygiene & Self-Care Fatigue': 'PH-07',  # NEW
    
    # Social/Personal Issues
    'Self-Esteem': 'SP-01',
    'Self Confidence': 'SP-04',
    'Body Image Issues': 'SP-10',
    'Self-Esteem Issues': 'SP-01',
    'Social Anxiety': 'SP-05',
    'Peer Pressure': 'SP-06',
    'Loneliness': 'SC-04',
    'Relationship Issues': 'SC-06',
    'Social Isolation': 'SC-04',
    'Social Media Pressure': 'SP-03',
    'Accent Anxiety': 'SP-02',
    'Imposter Syndrome': 'SP-08',
    'Judgement Fear': 'SP-09',
    'Homesickness & Isolation': 'SC-04',  # NEW
    
    # Campus Safety Issues
    'Harassment': 'SC-07',
    'Bullying': 'SC-02',
    'Privacy Concerns': 'SC-03',
    'Stalking': 'SH-02',
    'Theft': 'SH-01',
    'Theft Anxiety': 'SH-01',  # NEW
    'Security Concerns': 'SH-01',
    'Blackmail': 'SH-01',
    'Cybercrime': 'SH-01',
    'Cyberbullying & Blackmail': 'SC-07',  # NEW
    'Safety Concerns': 'SH-01',  # NEW
    
    # Campus Transport
    'Transport Issues': 'CT-03',
    'Commute Safety': 'CT-06',
    'Travel Anxiety': 'CT-03',
    
    # Stress & Anxiety (General)
    'Stress': 'AC-03',
    'Chronic Stress': 'PH-03',
    'Anxiety': 'AC-05',
    'General Anxiety': 'AC-05',
    'Panic': 'AC-05',
    
    # Depression
    'Depression': 'SE-01',
    'Mood Issues': 'SE-02',
    'Hopelessness': 'SE-03',
    'Spiritual Distress': 'SE-04',
    'Guilt & Shame Cycle': 'SE-02',  # NEW
    'Disconnect from Faith / Prayer': 'SE-04',  # NEW
    'Spiritual/Religious': 'SE-04',  # NEW
    
    # Addiction/Digital Issues
    'Gaming Addiction': 'AD-02',
    'Social Media Addiction': 'AD-01',
    'Phone Addiction': 'AD-01',
    'Substance Use': 'AD-03',
    'Caffeine / Energy Drink Reliance': 'AD-03',
    'Caffeine Reliance': 'AD-03',
    'Energy Drink Reliance': 'AD-03',
    'Caffeine Addiction': 'AD-03',
    'Smoking': 'AD-03',
    'Addiction/Habits': 'AD-02',  # NEW
    'Behavioral Issues': 'AD-02',  # NEW
}

# ============================================
# FIXED: ISSUE TO ADVISOR SPECIALIZATION MAPPING
# ============================================
ISSUE_TO_ADVISOR_SPECIALIZATION = {
    # Academic
    'Academic Pressure': ['Academic Counseling', 'Study Skills'],
    'Study Load': ['Academic Counseling'],
    'Exam Anxiety': ['Mental Health', 'Academic Counseling'],
    'Grades Performance': ['Academic Counseling'],
    'Coding Logic Issues': ['Academic Counseling'],
    'FYP Stress': ['Academic Counseling'],
    'Group Project Issues': ['Academic Counseling'],
    'LMS/Portal Issues': ['Student Support'],
    'Attendance Issues': ['Student Support'],
    'Grade Dispute': ['Academic Counseling'],
    'Public Speaking Fear': ['Counseling'],
    'Career Confusion': ['Career Counseling'],
    'Portfolio Building': ['Career Counseling'],
    
    # Financial
    'Financial Stress': ['Financial Aid', 'Student Support'],
    'Tuition Fees': ['Financial Aid'],
    'Living Expenses': ['Financial Aid', 'Student Support'],
    'Financial Aid': ['Financial Aid'],
    'Laptop Issues': ['Student Support'],
    
    # Residential
    'Hostel Issues': ['Student Support', 'Residential Affairs'],
    'Roommate Issues': ['Counseling', 'Student Support'],
    'Internet Problems': ['Student Support'],
    'Load Shedding': ['Student Support'],
    'Back Pain': ['Health Services'],
    'Abuse by Warden': ['Student Support', 'Administration'],
    'Mess Food Issues': ['Student Support'],
    'Cleaning Duties': ['Student Support'],
    
    # Family
    'Family Issues': ['Counseling', 'Mental Health'],
    'Parental Pressure': ['Counseling', 'Mental Health'],
    'Location Tracking': ['Counseling'],
    'Financial Guilt': ['Counseling', 'Financial Aid'],
    'Sibling Comparison': ['Counseling'],
    'Family Expectations': ['Counseling'],
    
    # Physical Health
    'Physical Health': ['Health Services', 'Mental Health'],
    'Sleep Problems': ['Health Services', 'Mental Health'],
    'Fatigue': ['Health Services', 'Mental Health'],
    'Exercise': ['Health Services'],
    'Body Image': ['Counseling', 'Mental Health'],
    'Hygiene Issues': ['Health Services', 'Mental Health'],
    'Stomach Issues': ['Health Services'],
    
    # Social/Personal
    'Self-Esteem': ['Mental Health', 'Counseling'],
    'Self Confidence': ['Mental Health', 'Counseling'],
    'Body Image Issues': ['Mental Health', 'Counseling'],
    'Social Anxiety': ['Mental Health', 'Counseling'],
    'Peer Pressure': ['Mental Health', 'Counseling'],
    'Loneliness': ['Mental Health', 'Student Support'],
    'Relationship Issues': ['Counseling', 'Mental Health'],
    'Social Isolation': ['Mental Health', 'Student Support'],
    'Social Media Pressure': ['Mental Health', 'Counseling'],
    'Accent Anxiety': ['Counseling'],
    'Imposter Syndrome': ['Mental Health', 'Counseling'],
    'Judgement Fear': ['Mental Health', 'Counseling'],
    
    # Campus Safety
    'Harassment': ['Mental Health', 'Campus Security', 'Counseling'],
    'Bullying': ['Mental Health', 'Student Support'],
    'Privacy Concerns': ['Student Support'],
    'Stalking': ['Campus Security', 'Mental Health'],
    'Theft': ['Campus Security', 'Student Support'],
    'Theft Anxiety': ['Mental Health', 'Campus Security', 'Counseling'],
    'Security Concerns': ['Campus Security', 'Mental Health'],
    'Blackmail': ['Campus Security', 'Mental Health'],
    'Cybercrime': ['Campus Security', 'Mental Health'],
    
    # Transport
    'Transport Issues': ['Student Support'],
    'Commute Safety': ['Campus Security', 'Student Support'],
    'Travel Anxiety': ['Mental Health', 'Counseling'],
    
    # General
    'Stress': ['Mental Health', 'Counseling'],
    'Chronic Stress': ['Mental Health', 'Counseling'],
    'Anxiety': ['Mental Health', 'Counseling'],
    'General Anxiety': ['Mental Health', 'Counseling'],
    'Panic': ['Mental Health', 'Counseling'],
    'Depression': ['Mental Health', 'Psychiatry'],
    'Mood Issues': ['Mental Health', 'Counseling'],
    'Hopelessness': ['Mental Health', 'Psychiatry'],
    'Spiritual Distress': ['Spiritual Counseling', 'Mental Health'],
    
    # Addiction
    'Gaming Addiction': ['Mental Health', 'Counseling'],
    'Social Media Addiction': ['Mental Health', 'Counseling'],
    'Phone Addiction': ['Mental Health', 'Counseling'],
    'Substance Use': ['Health Services', 'Mental Health'],
    'Caffeine / Energy Drink Reliance': ['Health Services', 'Mental Health', 'Counseling'],
    'Caffeine Reliance': ['Health Services', 'Mental Health'],
    'Energy Drink Reliance': ['Health Services', 'Mental Health'],
    'Caffeine Addiction': ['Health Services', 'Mental Health'],
    'Smoking': ['Health Services', 'Mental Health'],
}


def infer_issue_code_from_text(issue_text):
    """
    Smart fallback to infer issue code from issue text when exact match not found.
    Returns a tuple: (code, confidence, reason)
    """
    issue_lower = issue_text.lower()
    
    # Keyword-based inference
    keyword_mappings = {
        # Spiritual/Religious issues
        'faith': ('SE-04', 'Spiritual'),
        'prayer': ('SE-04', 'Spiritual'),
        'religious': ('SE-04', 'Spiritual'),
        'spiritual': ('SE-04', 'Spiritual'),
        'god': ('SE-04', 'Spiritual'),
        'allah': ('SE-04', 'Spiritual'),
        'mosque': ('SE-04', 'Spiritual'),
        'namaz': ('SE-04', 'Spiritual'),
        
        # Depression/Mood issues
        'guilt': ('SE-02', 'Mood'),
        'shame': ('SE-02', 'Mood'),
        'hopeless': ('SE-03', 'Depression'),
        'purpose': ('SE-03', 'Depression'),
        'meaningless': ('SE-03', 'Depression'),
        'nihilism': ('SE-03', 'Depression'),
        'empty': ('SE-03', 'Depression'),
        'suicide': ('SE-03', 'Depression'),
        
        # Academic issues
        'study': ('AC-01', 'Academic'),
        'exam': ('AC-03', 'Academic'),
        'grade': ('AC-04', 'Academic'),
        'gpa': ('AC-04', 'Academic'),
        'assignment': ('AC-01', 'Academic'),
        'university': ('AC-01', 'Academic'),
        'degree': ('AC-01', 'Academic'),
        'cs': ('AC-01', 'Academic'),
        'it': ('AC-01', 'Academic'),
        'coding': ('AC-08', 'Academic'),
        'fyp': ('AC-06', 'Academic'),
        'project': ('AC-07', 'Academic'),
        
        # Financial issues
        'money': ('FC-02', 'Financial'),
        'fee': ('FC-04', 'Financial'),
        'financial': ('FC-02', 'Financial'),
        'poor': ('FC-02', 'Financial'),
        'expense': ('FC-06', 'Financial'),
        
        # Family issues
        'family': ('FD-02', 'Family'),
        'parent': ('FD-02', 'Family'),
        'mother': ('FD-02', 'Family'),
        'father': ('FD-02', 'Family'),
        'home': ('FD-02', 'Family'),
        'marriage': ('FD-02', 'Family'),
        'wedding': ('FD-02', 'Family'),
        'relative': ('FD-02', 'Family'),
        'cousin': ('FD-01', 'Family'),
        'sibling': ('FD-01', 'Family'),
        'domestic': ('FD-02', 'Family'),
        
        # Social/Isolation issues
        'lonely': ('SC-04', 'Social'),
        'alone': ('SC-04', 'Social'),
        'friend': ('SC-06', 'Social'),
        'social': ('SP-05', 'Social'),
        'isolation': ('SC-04', 'Social'),
        'homesick': ('SC-04', 'Social'),
        
        # Safety/Security issues
        'safe': ('SH-01', 'Safety'),
        'theft': ('SH-01', 'Safety'),
        'steal': ('SH-01', 'Safety'),
        'harass': ('SC-07', 'Safety'),
        'bully': ('SC-02', 'Safety'),
        'blackmail': ('SH-01', 'Safety'),
        'stalk': ('SH-02', 'Safety'),
        
        # Physical Health
        'health': ('PH-01', 'Health'),
        'sleep': ('PH-03', 'Health'),
        'tired': ('PH-03', 'Health'),
        'fatigue': ('PH-03', 'Health'),
        'exercise': ('PH-04', 'Health'),
        'gym': ('PH-04', 'Health'),
        'hygiene': ('PH-07', 'Health'),
        'shower': ('PH-07', 'Health'),
        'body': ('PH-05', 'Health'),
        
        # Addiction/Behavioral
        'addiction': ('AD-02', 'Addiction'),
        'game': ('AD-02', 'Addiction'),
        'phone': ('AD-01', 'Addiction'),
        'social media': ('AD-01', 'Addiction'),
        'caffeine': ('AD-03', 'Addiction'),
        'smoke': ('AD-03', 'Addiction'),
        'behavior': ('AD-02', 'Addiction'),
        'habit': ('AD-02', 'Addiction'),
        'procrastination': ('AC-03', 'Addiction'),
        
        # Residential/Hostel
        'hostel': ('RE-02', 'Residential'),
        'room': ('RE-02', 'Residential'),
        'roommate': ('RE-02', 'Residential'),
        'mess': ('RE-01', 'Residential'),
        'food': ('RE-01', 'Residential'),
        'internet': ('RE-03', 'Residential'),
        'wifi': ('RE-03', 'Residential'),
        'light': ('RE-06', 'Residential'),
        'electricity': ('RE-06', 'Residential'),
        'living': ('RE-02', 'Residential'),
        'cleaning': ('RE-09', 'Residential'),
        
        # Self-Esteem/Confidence
        'confidence': ('SP-04', 'SelfEsteem'),
        'esteem': ('SP-01', 'SelfEsteem'),
        'worthless': ('SP-01', 'SelfEsteem'),
        'fraud': ('SP-08', 'SelfEsteem'),  # Imposter syndrome
        'imposter': ('SP-08', 'SelfEsteem'),
        
        # Career/Future
        'career': ('CF-04', 'Career'),
        'job': ('CF-04', 'Career'),
        'future': ('CF-04', 'Career'),
        'confused': ('CF-04', 'Career'),
    }
    
    # Check for keyword matches
    matched_codes = {}
    for keyword, (code, category) in keyword_mappings.items():
        if keyword in issue_lower:
            if code not in matched_codes:
                matched_codes[code] = {'count': 0, 'category': category, 'keywords': []}
            matched_codes[code]['count'] += 1
            matched_codes[code]['keywords'].append(keyword)
    
    if matched_codes:
        # Return the code with most keyword matches
        best_code = max(matched_codes.items(), key=lambda x: x[1]['count'])
        return (best_code[0], 'medium', f"Keyword match: {', '.join(best_code[1]['keywords'])}")
    
    # Ultimate fallback based on broad categories
    broad_categories = {
        'academic': 'AC-01',
        'study': 'AC-01',
        'financial': 'FC-02',
        'money': 'FC-02',
        'family': 'FD-02',
        'home': 'FD-02',
        'health': 'PH-01',
        'depression': 'SE-01',
        'sad': 'SE-01',
        'anxiety': 'AC-05',
        'stress': 'AC-03',
        'social': 'SC-04',
        'alone': 'SC-04',
        'addiction': 'AD-02',
        'habit': 'AD-02',
        'spiritual': 'SE-04',
        'religion': 'SE-04',
        'safety': 'SH-01',
        'security': 'SH-01',
        'fear': 'SH-01',
    }
    
    for keyword, code in broad_categories.items():
        if keyword in issue_lower:
            return (code, 'low', f"Broad category match: {keyword}")
    
    # If absolutely nothing matches, return generic academic stress
    return ('AC-03', 'fallback', 'No match found - defaulting to general stress')


def assign_remedies_to_student(arid_no, dominant_issues, severity, database):
    """Auto-assign remedies and advisors based on dominant issues/causes - WITH SMART FALLBACK"""
    assigned_remedies = []
    advisor_referrals = []
    advisor_assignments = []
    
    print(f"\n[Remedy Assignment] ========================================")
    print(f"[Remedy Assignment] Student: {arid_no}")
    print(f"[Remedy Assignment] Raw Issues: {dominant_issues}")
    print(f"[Remedy Assignment] Severity: {severity}")
    
    # Parse dominant issues and convert to codes
    issue_codes = []
    unmapped_issues = []
    
    for issue in dominant_issues:
        issue_str = str(issue).strip()
        print(f"[Remedy Assignment] Processing: '{issue_str}'")
        
        # If issue is already a code like "AC-01", use it directly
        if isinstance(issue, str) and '-' in issue and len(issue.split('-')) == 2:
            issue_codes.append(issue)
            print(f"[Remedy Assignment]   ✓ Using direct code: {issue}")
        else:
            # Try EXACT match first
            mapped_code = ISSUE_NAME_TO_CODE.get(issue_str)
            
            if mapped_code:
                issue_codes.append(mapped_code)
                print(f"[Remedy Assignment]   ✓ Exact mapped '{issue_str}' -> '{mapped_code}'")
            else:
                # Try PARTIAL exact matching (case insensitive)
                found = False
                issue_lower = issue_str.lower()
                
                for name, code in ISSUE_NAME_TO_CODE.items():
                    name_lower = name.lower()
                    if (name_lower in issue_lower or issue_lower in name_lower):
                        issue_codes.append(code)
                        print(f"[Remedy Assignment]   ✓ Partial matched '{issue_str}' -> '{code}' ({name})")
                        found = True
                        break
                
                if not found:
                    # SMART FALLBACK: Infer from text
                    inferred_code, confidence, reason = infer_issue_code_from_text(issue_str)
                    issue_codes.append(inferred_code)
                    print(f"[Remedy Assignment]   🔮 SMART FALLBACK '{issue_str}' -> '{inferred_code}' ({confidence}) - {reason}")
                    
                    # Only add to advisor referrals if confidence is low
                    if confidence == 'fallback':
                        unmapped_issues.append(issue_str)
    
    # Remove duplicates while preserving order
    seen = set()
    unique_issue_codes = []
    for code in issue_codes:
        if code not in seen:
            seen.add(code)
            unique_issue_codes.append(code)
    
    print(f"[Remedy Assignment] Unique codes to process: {unique_issue_codes}")
    
    # Process each issue code for remedies
    for issue_code in unique_issue_codes:
        print(f"[Remedy Assignment] Looking for remedies for code: {issue_code}")
        
        try:
            # Find remedies matching this sub-category
            remedies = database.session.execute(
                text("""
                    SELECT Remedy_ID, Title, Description, Remedy_Type, 
                           Duration_Minutes, Resource_Link, Linked_Sub_Category_ID, Target_Disease
                    FROM Remedy_Library
                    WHERE Linked_Sub_Category_ID = :issue_code
                    AND (Target_Severity = :severity OR Target_Severity = 'All' OR Target_Severity IS NULL)
                """),
                {'issue_code': issue_code, 'severity': severity}
            ).fetchall()
            
            print(f"[Remedy Assignment]   Found {len(remedies)} remedies for {issue_code}")
            
            if remedies:
                for remedy in remedies:
                    remedy_id = remedy[0]
                    
                    # Check if already assigned and not completed
                    # CORRECT
                    existing = database.session.execute(
                         text("""
                             SELECT Assignment_ID, Status 
                             FROM Student_Remedy_Assignment  # ✅ FIXED
                             WHERE Student_Arid_No = :arid AND Remedy_ID = :remedy_id
                             AND Status != 'Completed'
                         """),
                        {'arid': arid_no, 'remedy_id': remedy_id}
                    ).fetchone()
                    if not existing:
                        # Assign new remedy
                        database.session.execute(
                            text("""
                                INSERT INTO Student_Remedy_Assignment
                                (Student_Arid_No, Remedy_ID, Assigned_Date, Status, Completion_Date, Notes)
                                VALUES (:arid, :remedy_id, GETDATE(), 'Pending', NULL, :issue_code)
                            """),
                            {
                                'arid': arid_no, 
                                'remedy_id': remedy_id,
                                'issue_code': issue_code
                            }
                        )
                        assigned_remedies.append({
                            'remedy_id': remedy_id,
                            'title': remedy[1],
                            'description': remedy[2],
                            'type': remedy[3],
                            'duration': remedy[4],
                            'resource_link': remedy[5],
                            'issue_code': issue_code
                        })
                        print(f"[Remedy Assignment]   ✓ ASSIGNED: {remedy[1]}")
                    else:
                        print(f"[Remedy Assignment]   ⚠ Already assigned: {remedy[1]} (Status: {existing[1]})")
            else:
                # No specific remedy found - try to get generic remedy for the category
                print(f"[Remedy Assignment]   No specific remedies, trying category fallback...")
                
                # Get category prefix (e.g., 'SE' from 'SE-03')
                category_prefix = issue_code.split('-')[0] if '-' in issue_code else issue_code[:2]
                
                generic_remedies = database.session.execute(
                    text("""
                        SELECT TOP 2 Remedy_ID, Title, Description, Remedy_Type, 
                               Duration_Minutes, Resource_Link, Linked_Sub_Category_ID, Target_Disease
                        FROM Remedy_Library
                        WHERE Linked_Sub_Category_ID LIKE :prefix
                        AND (Target_Severity = :severity OR Target_Severity = 'All' OR Target_Severity IS NULL)
                        ORDER BY Remedy_ID
                    """),
                    {'prefix': f'{category_prefix}-%', 'severity': severity}
                ).fetchall()
                
                if generic_remedies:
                    for remedy in generic_remedies:
                        remedy_id = remedy[0]
                        
                        existing = database.session.execute(
                            text("""
                                SELECT Assignment_ID, Status 
                                FROM Student_Remedy_Assignment
                                WHERE Student_Arid_No = :arid AND Remedy_ID = :remedy_id
                                AND Status != 'Completed'
                            """),
                            {'arid': arid_no, 'remedy_id': remedy_id}
                        ).fetchone()
                        
                        if not existing:
                            database.session.execute(
                                text("""
                                    INSERT INTO Student_Remedy_Assignment
                                    (Student_Arid_No, Remedy_ID, Assigned_Date, Status, Completion_Date, Notes)
                                    VALUES (:arid, :remedy_id, GETDATE(), 'Pending', NULL, :issue_code)
                                """),
                                {
                                    'arid': arid_no, 
                                    'remedy_id': remedy_id,
                                    'issue_code': issue_code
                                }
                            )
                            assigned_remedies.append({
                                'remedy_id': remedy_id,
                                'title': remedy[1],
                                'description': remedy[2],
                                'type': remedy[3],
                                'duration': remedy[4],
                                'resource_link': remedy[5],
                                'issue_code': issue_code
                            })
                            print(f"[Remedy Assignment]   ✓ ASSIGNED GENERIC: {remedy[1]}")
                else:
                    # Ultimate fallback - assign a general wellness remedy
                    wellness_remedy = database.session.execute(
                        text("""
                            SELECT TOP 1 Remedy_ID, Title, Description, Remedy_Type, 
                                   Duration_Minutes, Resource_Link
                            FROM Remedy_Library
                            WHERE Linked_Sub_Category_ID = 'AC-01'
                            OR Remedy_ID = 1
                        """)
                    ).fetchone()
                    
                    if wellness_remedy:
                        remedy_id = wellness_remedy[0]
                        existing = database.session.execute(
                            text("""
                                SELECT Assignment_ID FROM Student_Remedy_Assignment
                                WHERE Student_Arid_No = :arid AND Remedy_ID = :remedy_id
                                AND Status != 'Completed'
                            """),
                            {'arid': arid_no, 'remedy_id': remedy_id}
                        ).fetchone()
                        
                        if not existing:
                            database.session.execute(
                                text("""
                                    INSERT INTO Student_Remedy_Assignment
                                    (Student_Arid_No, Remedy_ID, Assigned_Date, Status, Completion_Date, Notes)
                                    VALUES (:arid, :remedy_id, GETDATE(), 'Pending', NULL, 'General Wellness')
                                """),
                                {'arid': arid_no, 'remedy_id': remedy_id}
                            )
                            assigned_remedies.append({
                                'remedy_id': remedy_id,
                                'title': wellness_remedy[1],
                                'description': wellness_remedy[2],
                                'type': wellness_remedy[3],
                                'duration': wellness_remedy[4],
                                'resource_link': wellness_remedy[5],
                                'issue_code': 'GENERAL'
                            })
                            print(f"[Remedy Assignment]   ✓ ASSIGNED WELLNESS: {wellness_remedy[1]}")
                
        except Exception as e:
            print(f"[Remedy Assignment]   ERROR processing {issue_code}: {e}")
            traceback.print_exc()
    
    # Add unmapped issues to advisor referrals (only truly unknown ones)
    for unmapped in unmapped_issues:
        advisor_referrals.append(f"{unmapped}")
    
    # AUTO-ASSIGN ADVISOR IF NEEDED
    if advisor_referrals or severity in ['High', 'Severe']:
        print(f"[Advisor Assignment] Checking advisor assignment...")
        advisor_result = assign_advisor_to_student(arid_no, advisor_referrals, severity, database)
        advisor_assignments = advisor_result.get('assignments', [])
    
    database.session.commit()
    
    # FORCE CHECK IF DATA EXISTS
    check = database.session.execute(
        text("SELECT * FROM Student_Remedy_Assignment WHERE Student_Arid_No = :arid"),
        {'arid': arid_no}
    ).fetchall()
    print(f"[Remedy Assignment] VERIFICATION - Found in DB after commit: {len(check)} rows")
    for row in check:
        print(f"  - Remedy_ID: {row[1]}, Status: {row[3]}")
    
    print(f"[Remedy Assignment] ========================================")
    print(f"[Remedy Assignment] TOTAL ASSIGNED: {len(assigned_remedies)}")
    print(f"[Remedy Assignment] ADVISOR REFERRALS: {len(advisor_referrals)}")
    print(f"[Remedy Assignment] ADVISOR ASSIGNMENTS: {len(advisor_assignments)}")
    print(f"[Remedy Assignment] ========================================\n")
    
    return {
        'assigned': assigned_remedies,
        'advisor_referrals': advisor_referrals,
        'advisor_assignments': advisor_assignments
    }

def assign_advisor_to_student(arid_no, issues, severity, database):
    """Auto-assign best matching advisor to student based on issues"""
    print(f"\n[Advisor Assignment] ========================================")
    print(f"[Advisor Assignment] Student: {arid_no}")
    print(f"[Advisor Assignment] Issues: {issues}")
    print(f"[Advisor Assignment] Severity: {severity}")
    
    assignments = []
    
    try:
        # Check if student already has an advisor
        current_advisor = database.session.execute(
            text("SELECT Advisor_ID FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if current_advisor and current_advisor[0]:
            print(f"[Advisor Assignment] Student already has advisor ID: {current_advisor[0]}")
            existing_advisor_id = current_advisor[0]
        else:
            existing_advisor_id = None
        
        # Determine required specializations based on issues
        required_specs = set()
        for issue in issues:
            issue_specs = ISSUE_TO_ADVISOR_SPECIALIZATION.get(issue, ['General Counseling'])
            required_specs.update(issue_specs)
        
        print(f"[Advisor Assignment] Required specializations: {required_specs}")
        
        # Find best matching advisor
        if required_specs:
            spec_conditions = ' OR '.join([
                "Specialization LIKE :spec{}".format(i) 
                for i in range(len(required_specs))
            ])
            
            query = text(f"""
                SELECT TOP 1 Advisor_ID, Full_Name, Email, Phone, Department, 
                       Specialization, Office_Location, Available_Hours
                FROM Advisors
                WHERE Is_Active = 1
                AND ({spec_conditions})
                ORDER BY 
                    CASE Department 
                        WHEN (SELECT Department FROM Students WHERE Student_Arid_No = :arid) 
                        THEN 0 ELSE 1 
                    END,
                    (SELECT COUNT(*) FROM Advisor_Referrals WHERE Advisor_ID = Advisors.Advisor_ID AND Status = 'Pending') ASC
            """)
            
            params = {'arid': arid_no}
            for i, spec in enumerate(required_specs):
                params[f'spec{i}'] = f'%{spec}%'
            
            best_advisor = database.session.execute(query, params).fetchone()
        else:
            best_advisor = None
        
        # If no specialization match, get any active advisor from same department
        if not best_advisor:
            best_advisor = database.session.execute(
                text("""
                    SELECT TOP 1 a.Advisor_ID, a.Full_Name, a.Email, a.Phone, 
                           a.Department, a.Specialization, a.Office_Location, a.Available_Hours
                    FROM Advisors a
                    WHERE a.Is_Active = 1
                    ORDER BY 
                        CASE a.Department 
                            WHEN (SELECT Department FROM Students WHERE Student_Arid_No = :arid) 
                            THEN 0 ELSE 1 
                        END,
                        (SELECT COUNT(*) FROM Advisor_Referrals WHERE Advisor_ID = a.Advisor_ID AND Status = 'Pending') ASC
                """),
                {'arid': arid_no}
            ).fetchone()
        
        if best_advisor:
            advisor_id = best_advisor[0]
            advisor_name = best_advisor[1]
            
            print(f"[Advisor Assignment] Selected advisor: {advisor_name} (ID: {advisor_id})")
            
            # Assign advisor to student if not already assigned
            if not existing_advisor_id:
                database.session.execute(
                    text("UPDATE Students SET Advisor_ID = :advisor_id WHERE Student_Arid_No = :arid"),
                    {'advisor_id': advisor_id, 'arid': arid_no}
                )
                print(f"[Advisor Assignment] ✓ Assigned advisor to student record")
            
            # Create referral records for each issue
            for issue in issues:
                existing_referral = database.session.execute(
                    text("""
                        SELECT Referral_ID FROM Advisor_Referrals
                        WHERE Student_Arid_No = :arid 
                        AND Issue_Category = :issue
                        AND Status IN ('Pending', 'Scheduled')
                    """),
                    {'arid': arid_no, 'issue': str(issue)[:100]}
                ).fetchone()
                
                if not existing_referral:
                    database.session.execute(
                        text("""
                            INSERT INTO Advisor_Referrals
                            (Student_Arid_No, Advisor_ID, Issue_Category, Referral_Reason, 
                             Referral_Date, Status, Created_By)
                            VALUES (:arid, :advisor_id, :issue, :reason, GETDATE(), 'Pending', 'System')
                        """),
                        {
                            'arid': arid_no,
                            'advisor_id': advisor_id,
                            'issue': str(issue)[:100],
                            'reason': f"Auto-referral: No self-help remedy available for {issue}. Severity: {severity}"
                        }
                    )
                    print(f"[Advisor Assignment] ✓ Created referral for: {issue}")
                else:
                    print(f"[Advisor Assignment] Referral already exists for: {issue}")
            
            assignments.append({
                'advisor_id': advisor_id,
                'advisor_name': advisor_name,
                'email': best_advisor[2],
                'phone': best_advisor[3],
                'department': best_advisor[4],
                'specialization': best_advisor[5],
                'office': best_advisor[6],
                'hours': best_advisor[7],
                'issues_assigned': issues,
                'is_new_assignment': existing_advisor_id is None
            })
        else:
            print(f"[Advisor Assignment] ✗ No active advisor found!")
            
    except Exception as e:
        print(f"[Advisor Assignment] ERROR: {e}")
        traceback.print_exc()
    
    print(f"[Advisor Assignment] ========================================\n")
    
    return {
        'assignments': assignments,
        'assigned': len(assignments) > 0
    }


# ==================== LOGIN FLOW CHECK ENDPOINT ====================

@dashboard_bp.route('/student/check-first-login/<arid_no>', methods=['GET'])
def check_first_login(arid_no):
    """Check if student has completed any assessment - for login flow"""
    try:
        database = get_db()
        
        # Check if student has any diagnosis results (completed at least one session)
        result = database.session.execute(
            text("""
                SELECT TOP 1 Session_Number, Date_Taken 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid
                ORDER BY Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if result:
            # Student has completed at least one assessment
            return jsonify({
                'success': True,
                'has_completed_assessment': True,
                'last_session': result[0],
                'last_assessment_date': result[1].strftime('%Y-%m-%d %H:%M') if result[1] else None,
                'redirect_to': 'dashboard'
            })
        else:
            # First time login - needs to complete profile
            return jsonify({
                'success': True,
                'has_completed_assessment': False,
                'redirect_to': 'complete_profile'
            })
            
    except Exception as e:
        print(f"[Check First Login ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== ADVISOR ENDPOINTS ====================

@dashboard_bp.route('/advisors', methods=['GET'])
def get_all_advisors():
    """Get all active advisors"""
    try:
        database = get_db()
        
        result = database.session.execute(
            text("""
                SELECT Advisor_ID, Full_Name, Email, Phone, Department, 
                       Specialization, Office_Location, Available_Hours
                FROM Advisors
                WHERE Is_Active = 1
                ORDER BY Department, Full_Name
            """)
        )
        
        advisors = []
        for row in result:
            advisors.append({
                'advisor_id': row[0],
                'full_name': row[1],
                'email': row[2],
                'phone': row[3],
                'department': row[4],
                'specialization': row[5],
                'office_location': row[6],
                'available_hours': row[7]
            })
        
        return jsonify({
            'success': True,
            'advisors': advisors,
            'count': len(advisors)
        })
        
    except Exception as e:
        print(f"[Get Advisors ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/student/advisor/<arid_no>', methods=['GET'])
def get_student_advisor(arid_no):
    """Get assigned advisor details for a student"""
    try:
        database = get_db()
        
        result = database.session.execute(
            text("""
                SELECT a.Advisor_ID, a.Full_Name, a.Email, a.Phone, 
                       a.Department, a.Specialization, a.Office_Location, 
                       a.Available_Hours, s.Advisor_ID as Has_Advisor
                FROM Students s
                LEFT JOIN Advisors a ON s.Advisor_ID = a.Advisor_ID
                WHERE s.Student_Arid_No = :arid
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result or not result[0]:
            return jsonify({
                'success': True,
                'has_advisor': False,
                'message': 'No advisor assigned'
            })
        
        referrals = database.session.execute(
            text("""
                SELECT Referral_ID, Issue_Category, Referral_Reason, 
                       Referral_Date, Status, Advisor_Notes
                FROM Advisor_Referrals
                WHERE Student_Arid_No = :arid AND Status IN ('Pending', 'Scheduled')
                ORDER BY Referral_Date DESC
            """),
            {'arid': arid_no}
        ).fetchall()
        
        return jsonify({
            'success': True,
            'has_advisor': True,
            'advisor': {
                'advisor_id': result[0],
                'full_name': result[1],
                'email': result[2],
                'phone': result[3],
                'department': result[4],
                'specialization': result[5],
                'office_location': result[6],
                'available_hours': result[7]
            },
            'pending_referrals': [
                {
                    'referral_id': r[0],
                    'issue_category': r[1],
                    'referral_reason': r[2],
                    'referral_date': r[3].strftime('%Y-%m-%d %H:%M') if r[3] else None,
                    'status': r[4],
                    'advisor_notes': r[5]
                } for r in referrals
            ],
            'referral_count': len(referrals)
        })
        
    except Exception as e:
        print(f"[Get Student Advisor ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/student/request-advisor', methods=['POST'])
def request_advisor_appointment():
    """Student requests an appointment with their advisor"""
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        preferred_date = data.get('preferred_date')
        concerns = data.get('concerns', '')
        issue_category = data.get('issue_category', 'General')
        
        if not arid_no:
            return jsonify({'success': False, 'message': 'ARID required'}), 400
        
        database = get_db()
        
        student = database.session.execute(
            text("SELECT Advisor_ID FROM Students WHERE Student_Arid_No = :arid"),
            {'arid': arid_no}
        ).fetchone()
        
        if not student or not student[0]:
            return jsonify({
                'success': False, 
                'message': 'No advisor assigned. Please contact administration.'
            }), 400
        
        advisor_id = student[0]
        
        database.session.execute(
            text("""
                INSERT INTO Advisor_Appointments
                (Student_Arid_No, Advisor_ID, Appointment_Date, Status, 
                 Student_Concerns, Notes)
                VALUES (:arid, :advisor_id, :appt_date, 'Requested', :concerns, :issue)
            """),
            {
                'arid': arid_no,
                'advisor_id': advisor_id,
                'appt_date': preferred_date,
                'concerns': concerns,
                'issue': issue_category
            }
        )
        
        existing_referral = database.session.execute(
            text("""
                SELECT Referral_ID FROM Advisor_Referrals
                WHERE Student_Arid_No = :arid AND Issue_Category = :issue
                AND Status IN ('Pending', 'Scheduled')
            """),
            {'arid': arid_no, 'issue': issue_category}
        ).fetchone()
        
        if not existing_referral:
            database.session.execute(
                text("""
                    INSERT INTO Advisor_Referrals
                    (Student_Arid_No, Advisor_ID, Issue_Category, Referral_Reason,
                     Referral_Date, Status, Created_By)
                    VALUES (:arid, :advisor_id, :issue, :reason, GETDATE(), 'Scheduled', 'Student')
                """),
                {
                    'arid': arid_no,
                    'advisor_id': advisor_id,
                    'issue': issue_category,
                    'reason': f"Student requested appointment: {concerns}"
                }
            )
        
        database.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Appointment request submitted successfully'
        })
        
    except Exception as e:
        database.session.rollback()
        print(f"[Request Appointment ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/advisor/referrals/<advisor_id>', methods=['GET'])
def get_advisor_referrals(advisor_id):
    """Get all referrals for an advisor (advisor view)"""
    try:
        database = get_db()
        
        advisor_check = database.session.execute(
            text("SELECT Advisor_ID, Full_Name FROM Advisors WHERE Advisor_ID = :advisor_id AND Is_Active = 1"),
            {'advisor_id': advisor_id}
        ).fetchone()
        
        if not advisor_check:
            return jsonify({
                'success': False,
                'message': 'Advisor not found or inactive'
            }), 404
        
        result = database.session.execute(
            text("""
                SELECT 
                    ar.Referral_ID, 
                    ar.Student_Arid_No, 
                    s.First_Name + ' ' + s.Last_Name as Student_Name,
                    s.Department, 
                    s.Current_Semester,
                    s.Email as Student_Email,
                    ar.Issue_Category, 
                    ar.Referral_Reason,
                    ar.Referral_Date, 
                    ar.Status, 
                    ar.Advisor_Notes,
                    ar.Session_Date,
                    ar.Created_By
                FROM Advisor_Referrals ar
                JOIN Students s ON ar.Student_Arid_No = s.Student_Arid_No
                WHERE ar.Advisor_ID = :advisor_id
                ORDER BY 
                    CASE ar.Status 
                        WHEN 'Pending' THEN 0 
                        WHEN 'Scheduled' THEN 1 
                        WHEN 'Contacted' THEN 2
                        ELSE 3 
                    END,
                    ar.Referral_Date DESC
            """),
            {'advisor_id': advisor_id}
        )
        
        referrals = []
        pending_count = 0
        scheduled_count = 0
        contacted_count = 0
        
        for row in result:
            status = row[9]
            if status == 'Pending':
                pending_count += 1
            elif status == 'Scheduled':
                scheduled_count += 1
            elif status == 'Contacted':
                contacted_count += 1
            
            # Safely calculate is_urgent
            referral_date = row[8]
            is_urgent = False
            if status == 'Pending' and referral_date:
                try:
                    if isinstance(referral_date, datetime):
                        is_urgent = (datetime.now() - referral_date).days > 3
                    else:
                        # Try to parse if it's a string
                        parsed_date = datetime.strptime(str(referral_date), '%Y-%m-%d %H:%M:%S')
                        is_urgent = (datetime.now() - parsed_date).days > 3
                except:
                    is_urgent = False
            
            referrals.append({
                'referral_id': row[0],
                'student_arid': row[1],
                'student_name': row[2],
                'department': row[3],
                'semester': row[4],
                'student_email': row[5],
                'issue_category': row[6],
                'referral_reason': row[7],
                'referral_date': referral_date.strftime('%Y-%m-%d %H:%M') if referral_date else None,
                'status': status,
                'advisor_notes': row[10],
                'session_date': row[11].strftime('%Y-%m-%d %H:%M') if row[11] else None,
                'created_by': row[12],
                'is_urgent': is_urgent
            })
        
        total_referrals = len(referrals)
        
        return jsonify({
            'success': True,
            'advisor_id': advisor_id,
            'advisor_name': advisor_check[1],
            'summary': {
                'total': total_referrals,
                'pending': pending_count,
                'scheduled': scheduled_count,
                'contacted': contacted_count,
                'other': total_referrals - pending_count - scheduled_count - contacted_count
            },
            'referrals': referrals,
            'pending_count': pending_count
        })
        
    except Exception as e:
        print(f"[Get Advisor Referrals ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/advisor/referral/<referral_id>/update', methods=['POST'])
def update_referral_status(referral_id):
    """Advisor updates referral status and adds notes"""
    try:
        data = request.get_json()
        new_status = data.get('status')
        notes = data.get('notes', '')
        session_date = data.get('session_date')
        
        database = get_db()
        
        update_fields = ["Status = :status", "Advisor_Notes = :notes"]
        params = {'referral_id': referral_id, 'status': new_status, 'notes': notes}
        
        if session_date:
            update_fields.append("Session_Date = :session_date")
            params['session_date'] = session_date
        
        query = text(f"""
            UPDATE Advisor_Referrals
            SET {', '.join(update_fields)}
            WHERE Referral_ID = :referral_id
        """)
        
        database.session.execute(query, params)
        database.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Referral updated to {new_status}'
        })
        
    except Exception as e:
        database.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500


# ==================== EXISTING ENDPOINTS ====================

@dashboard_bp.route('/questions/daily', methods=['GET'])
def get_daily_questions():
    """Get daily questions with conditional logic info"""
    try:
        database = get_db()
        
        result = database.session.execute(
            text("""
                SELECT 
                    D_Question_ID,
                    Question_Text,
                    Input_Type,
                    Target_Column,
                    Options_JSON,
                    Display_Order,
                    Parent_Question_ID,
                    Show_When_Value
                FROM Daily_Question_Bank
                ORDER BY Display_Order
            """)
        )
        
        questions = []
        
        for row in result:
            options = {}
            if row[4]:
                try:
                    options = json.loads(row[4])
                except:
                    options = {}
            
            questions.append({
                'id': row[0],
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
            'questions': questions
        })
        
    except Exception as e:
        print(f"[Daily Questions ERROR] {traceback.format_exc()}")
        return jsonify({
            'success': False, 
            'message': str(e)
        }), 500


@dashboard_bp.route('/questions/weekly', methods=['GET'])
def get_weekly_questions():
    """Get weekly questions from Weekly_Question_Bank"""
    try:
        database = get_db()
        
        result = database.session.execute(
            text("""
                SELECT 
                    W_Question_ID,
                    Question_Text,
                    Input_Type,
                    Target_Column,
                    Options_JSON,
                    Display_Order
                FROM Weekly_Question_Bank
                ORDER BY Display_Order
            """)
        )
        
        questions = []
        
        for row in result:
            options = {}
            if row[4]:
                try:
                    options = json.loads(row[4])
                except:
                    options = {}
            
            questions.append({
                'id': row[0],
                'W_Question_ID': row[0],
                'Question_Text': row[1],
                'Input_Type': row[2],
                'Target_Column': row[3],
                'Options_JSON': options,
                'Display_Order': row[5]
            })
        
        return jsonify({
            'success': True,
            'questions': questions
        })
        
    except Exception as e:
        print(f"[Weekly Questions ERROR] {traceback.format_exc()}")
        return jsonify({
            'success': False, 
            'message': str(e)
        }), 500



def calculate_daily_health_percentage(mood_score, sleep_hours, stress_level):
    """Calculate daily health percentage based on inputs"""
    try:
        mood = float(mood_score) if mood_score else 5
        sleep = float(sleep_hours) if sleep_hours else 6
        stress = float(stress_level) if stress_level else 5
        
        mood_component = (mood / 10) * 40
        sleep_component = min((sleep / 8), 1) * 30
        stress_component = ((10 - stress) / 10) * 30
        
        total = mood_component + sleep_component + stress_component
        return round(total, 1)
    except:
        return 50.0


def update_session_health(arid_no, daily_health_percent, database):
    """Update the latest session with current daily health percentage"""
    try:
        latest = database.session.execute(
            text("""
                SELECT TOP 1 Session_Number, Date_Taken 
                FROM Diagnosis_Results 
                WHERE Student_Arid_No = :arid 
                ORDER BY Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if latest:
            session_num = latest[0]
            database.session.execute(
                text("""
                    UPDATE Diagnosis_Results 
                    SET Daily_Health_Tracking = :health,
                        Last_Daily_Checkin = GETDATE()
                    WHERE Student_Arid_No = :arid 
                    AND Session_Number = :session
                """),
                {
                    'arid': arid_no,
                    'session': session_num,
                    'health': daily_health_percent
                }
            )
            print(f"[Session Health] Updated Session {session_num} with daily health: {daily_health_percent}%")
    except Exception as e:
        print(f"[Session Health] Could not update: {e}")




@dashboard_bp.route('/daily-checkins/<arid_no>', methods=['GET'])
def get_daily_checkins(arid_no):
    """Get daily check-ins for a student"""
    conn = None
    try:
        print(f"[Daily Checkins] Fetching for {arid_no}")
        conn = get_connection()
        cursor = conn.cursor()
        
        cursor.execute("""
            SELECT TOP (10) [Log_ID], [Student_Arid_No], [Checkin_Date], [Mood_Score],
                  [Sleep_Hours], [Stress_Level], [Quiz_Subject], [Assignment_Due_Date],
                  [Note], [Remedies_Completed_Count]
            FROM [Daily_Checkins]
            WHERE [Student_Arid_No] = ?
            ORDER BY [Checkin_Date] DESC
        """, (arid_no,))
        
        columns = [column[0] for column in cursor.description]
        results = []
        for row in cursor.fetchall():
            row_dict = dict(zip(columns, row))
            if row_dict.get('Checkin_Date'):
                row_dict['Checkin_Date'] = row_dict['Checkin_Date'].strftime('%Y-%m-%d') if hasattr(row_dict['Checkin_Date'], 'strftime') else str(row_dict['Checkin_Date'])
            if row_dict.get('Assignment_Due_Date'):
                row_dict['Assignment_Due_Date'] = row_dict['Assignment_Due_Date'].strftime('%Y-%m-%d') if hasattr(row_dict['Assignment_Due_Date'], 'strftime') else str(row_dict['Assignment_Due_Date'])
            results.append(row_dict)
        
        print(f"[Daily Checkins] Found {len(results)} records")
        return jsonify(results)
        
    except Exception as e:
        print(f"[Daily Checkins ERROR] {traceback.format_exc()}")
        return jsonify({'error': str(e)}), 500
    finally:
        if conn:
            conn.close()


@dashboard_bp.route('/weekly-checkins/<arid_no>', methods=['GET'])
def get_weekly_checkins(arid_no):
    """Get weekly check-ins for a student"""
    conn = None
    try:
        conn = get_connection()
        cursor = conn.cursor()
        
        cursor.execute("""
            SELECT TOP (10) Week_ID, Student_Arid_No, Week_Start_Date,
                  Avg_Mood_Score, Productivity_Score, Remedies_Followed_Count, Primary_Stressor_Note
            FROM Weekly_Checkins
            WHERE Student_Arid_No = ?
            ORDER BY Week_Start_Date DESC
        """, (arid_no,))
        
        columns = [column[0] for column in cursor.description]
        results = []
        for row in cursor.fetchall():
            row_dict = dict(zip(columns, row))
            if row_dict.get('Week_Start_Date'):
                row_dict['Week_Start_Date'] = row_dict['Week_Start_Date'].strftime('%Y-%m-%d') if hasattr(row_dict['Week_Start_Date'], 'strftime') else str(row_dict['Week_Start_Date'])
            results.append(row_dict)
        
        return jsonify(results)
        
    except Exception as e:
        return jsonify({'error': str(e)}), 500
    finally:
        if conn:
            conn.close()


@dashboard_bp.route('/health-status/<arid_no>', methods=['GET'])
def get_health_status(arid_no):
    """Get detailed health status with screening/deepdive breakdown"""
    conn = None
    try:
        conn = get_connection()
        cursor = conn.cursor()
        
        cursor.execute("""
            SELECT TOP 1 
                Total_Stress_Score, Total_Anxiety_Score, Total_Depression_Score,
                Dominant_Issue_Category, Severity_Label, Date_Taken,
                Screening_Stress_Percent, Screening_Anxiety_Percent, Screening_Depression_Percent,
                DeepDive_Stress_Percent, DeepDive_Anxiety_Percent, DeepDive_Depression_Percent,
                Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent, Is_Combined,
                Daily_Health_Tracking, Last_Daily_Checkin
            FROM Diagnosis_Results
            WHERE Student_Arid_No = ?
            ORDER BY Date_Taken DESC
        """, (arid_no,))
        
        row = cursor.fetchone()
        
        if not row:
            return jsonify({'success': False, 'message': 'No assessment found'}), 404
        
        (total_stress, total_anxiety, total_depression, dominant_issues, severity_label, date_taken,
         screen_stress, screen_anxiety, screen_depression, deep_stress, deep_anxiety, deep_depression,
         final_stress, final_anxiety, final_depression, is_combined,
         daily_health, last_daily_checkin) = row
        
        is_combined = bool(is_combined) if is_combined else False
        
        cursor.execute("""
            SELECT TOP 7 Checkin_Date, Mood_Score, Sleep_Hours, Stress_Level
            FROM Daily_Checkins
            WHERE Student_Arid_No = ?
            ORDER BY Checkin_Date DESC
        """, (arid_no,))
        
        daily_trend = []
        for trend_row in cursor.fetchall():
            daily_trend.append({
                'date': trend_row[0].strftime('%Y-%m-%d') if hasattr(trend_row[0], 'strftime') else str(trend_row[0]),
                'mood': trend_row[1],
                'sleep': trend_row[2],
                'stress': trend_row[3]
            })
        
        response = {
            'success': True,
            'is_combined': is_combined,
            'overall_level': severity_label,
            'percentages': {
                'Stress': float(final_stress) if final_stress else 0,
                'Anxiety': float(final_anxiety) if final_anxiety else 0,
                'Depression': float(final_depression) if final_depression else 0
            },
            'daily_health': {
                'current_percent': float(daily_health) if daily_health else None,
                'last_checkin': last_daily_checkin.strftime('%Y-%m-%d %H:%M') if last_daily_checkin and hasattr(last_daily_checkin, 'strftime') else None,
                'trend': daily_trend
            },
            'dominant_issues': dominant_issues.split(', ') if dominant_issues else [],
            'date_taken': date_taken.strftime('%Y-%m-%d %H:%M') if date_taken else None
        }
        
        if is_combined:
            response['breakdown'] = {
                'screening': {
                    'Stress': float(screen_stress) if screen_stress else 0,
                    'Anxiety': float(screen_anxiety) if screen_anxiety else 0,
                    'Depression': float(screen_depression) if screen_depression else 0
                },
                'deepdive': {
                    'Stress': float(deep_stress) if deep_stress else 0,
                    'Anxiety': float(deep_anxiety) if deep_anxiety else 0,
                    'Depression': float(deep_depression) if deep_depression else 0
                }
            }
        
        return jsonify(response)
        
    except Exception as e:
        import traceback
        print(f"[Health Status Error] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        if conn:
            conn.close()


@dashboard_bp.route('/results/final/<arid_no>', methods=['GET'])
def get_final_results(arid_no):
    """Get final diagnosis results and auto-assign remedies and advisor"""
    try:
        database = get_db()  # Use SQLAlchemy only
        
        # Use SQLAlchemy text() instead of raw pyodbc
        result = database.session.execute(
            text("""
                SELECT TOP 1 
                    Session_Number,
                    Total_Stress_Score, Total_Anxiety_Score, Total_Depression_Score,
                    Dominant_Issue_Category,
                    Severity_Label,
                    Date_Taken,
                    Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent,
                    DeepDive_Stress_Percent, DeepDive_Anxiety_Percent, DeepDive_Depression_Percent,
                    Is_Combined
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({'success': False, 'message': 'No assessment found'}), 404
        
        # Unpack result (now using index access on Row object)
        session_num = result[0]
        stress = result[1]
        anxiety = result[2]
        depression = result[3]
        dominant_issues = result[4]
        severity = result[5]
        date_taken = result[6]
        final_stress = result[7]
        final_anxiety = result[8]
        final_depression = result[9]
        deepdive_stress = result[10]
        deepdive_anxiety = result[11]
        deepdive_depression = result[12]
        is_combined = result[13]
        
        print(f"[Final Results] ========================================")
        print(f"[Final Results] Session: {session_num}")
        print(f"[Final Results] Raw dominant_issues from DB: {dominant_issues}")
        print(f"[Final Results] Severity: {severity}")
        
        issues_list = []
        if dominant_issues:
            for separator in [',', '|', ';']:
                if separator in dominant_issues:
                    issues_list = [i.strip() for i in dominant_issues.split(separator) if i.strip()]
                    break
            else:
                issues_list = [dominant_issues.strip()]
        
        print(f"[Final Results] Parsed issues list: {issues_list}")
        
        # AUTO-ASSIGN REMEDIES based on issues - NOW USING SAME SQLALCHEMY SESSION
        remedy_result = assign_remedies_to_student(arid_no, issues_list, severity, database)
        
        # ... rest of function unchanged ...
        
    except Exception as e:
        print(f"[Final Results ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500
@dashboard_bp.route('/student/session-details/<arid_no>/<int:session_number>', methods=['GET'])
def get_session_details(arid_no, session_number):
    """Get detailed session information including student responses"""
    conn = None
    try:
        database = get_db()
        conn = get_connection()
        cursor = conn.cursor()
        
        print(f"[Session Details] ========================================")
        print(f"[Session Details] ARID: {arid_no}, Session: {session_number}")
        
        # Get main diagnosis result
        cursor.execute("""
            SELECT 
                Session_Number, Total_Stress_Score, Total_Anxiety_Score, Total_Depression_Score,
                Dominant_Issue_Category, Severity_Label, Date_Taken,
                Screening_Stress_Percent, Screening_Anxiety_Percent, Screening_Depression_Percent,
                DeepDive_Stress_Percent, DeepDive_Anxiety_Percent, DeepDive_Depression_Percent,
                Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent,
                Is_Combined, Is_Completed
            FROM Diagnosis_Results
            WHERE Student_Arid_No = ? AND Session_Number = ?
        """, (arid_no, session_number))
        
        row = cursor.fetchone()
        if not row:
            print(f"[Session Details] ❌ No diagnosis found")
            return jsonify({'success': False, 'message': 'Session not found'}), 404
            
        print(f"[Session Details] ✓ Found diagnosis: Severity={row[5]}")
        
        # Get responses
        cursor.execute("""
            SELECT 
                sr.Response_ID,
                qb.Question_Text,
                sr.Selected_Option,
                sr.Score_Generated,
                sc.Category_Name,
                sc.Sub_Category_Name,
                sc.Sub_Category_ID
            FROM Student_Responses sr
            JOIN Question_Bank qb ON sr.Question_ID = qb.Question_ID
            LEFT JOIN Sub_Categories sc ON qb.Linked_Sub_Category_ID = sc.Sub_Category_ID
            WHERE sr.Session_Number = ? AND sr.Student_Arid_No = ?
            ORDER BY sr.Response_ID
        """, (session_number, arid_no))
        
        raw_rows = cursor.fetchall()
        print(f"[Session Details] ✓ Fetched {len(raw_rows)} responses")
        
        # DEBUG: Print first 5 raw rows
        for i, row in enumerate(raw_rows[:5]):
            print(f"[Session Details]   Raw Row {i}: ID={row[0]}, Option={row[2]}, Type={type(row[2])}")
        
        responses = []
        for resp_row in raw_rows:
            try:
                # Handle Selected_Option - could be int, string, or None
                selected_option = resp_row[2]
                
                if selected_option is None:
                    answer_val = 0
                elif isinstance(selected_option, int):
                    answer_val = selected_option
                else:
                    # Try to parse as string
                    try:
                        answer_val = int(str(selected_option).strip())
                    except (ValueError, TypeError):
                        answer_val = 0
                
                responses.append({
                    'response_id': resp_row[0],
                    'question': resp_row[1],
                    'answer': answer_val,  # ✅ Properly converted to int
                    'score': resp_row[3],
                    'category': resp_row[4] or 'General',
                    'sub_category': resp_row[5] or '',
                    'sub_category_id': resp_row[6] or ''
                })
            except Exception as e:
                print(f"[Session Details] Error processing row {resp_row[0]}: {e}")
                continue
        
        print(f"[Session Details] ✓ Processed {len(responses)} responses")
        print(f"[Session Details] ========================================")
        
        # Format date
        date_taken = row[6]
        formatted_date = None
        if date_taken:
            if isinstance(date_taken, datetime):
                formatted_date = date_taken.strftime('%Y-%m-%d %H:%M')
            else:
                formatted_date = str(date_taken)
        
        return jsonify({
            'success': True,
            'result': {
                'session_number': row[0],
                'severity': row[5],
                'dominant_issues': [i.strip() for i in (row[4] or '').replace('|', ',').replace(';', ',').split(',') if i.strip()],
                'date_taken': formatted_date,
                'percentages': {
                    'Stress': float(row[10]) if row[10] is not None else (float(row[13]) if row[13] is not None else 0),
                    'Anxiety': float(row[11]) if row[11] is not None else (float(row[14]) if row[14] is not None else 0),
                    'Depression': float(row[12]) if row[12] is not None else (float(row[15]) if row[15] is not None else 0)
                },
                'is_combined': bool(row[16]) if row[16] else False,
                'is_completed': bool(row[17]) if row[17] else False
            },
            'deepdive': {
                'responses': responses,
                'count': len(responses)
            }
        })
        
    except Exception as e:
        print(f"[Session Details ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500
    finally:
        if conn:
            conn.close()

# ============================================
# SIMPLIFIED REMEDY ENDPOINTS - Just fetch pre-assigned remedies
# ============================================

@dashboard_bp.route('/student/remedies/<arid_no>', methods=['GET'])
def get_student_remedies(arid_no):
    """
    Get all active remedies for a student from Student_Remedy_Assignment table.
    Remedies are auto-assigned when DeepDive results are saved.
    """
    try:
        database = get_db()
        
        print(f"[Get Remedies] Fetching remedies for student: {arid_no}")
        
        # Get the latest Result_ID for this student
        result = database.session.execute(
            text("""
                SELECT TOP 1 Result_ID, Dominant_Issue_Category, Severity_Label
                FROM Diagnosis_Results
                WHERE Student_Arid_No = :arid
                ORDER BY Date_Taken DESC
            """),
            {'arid': arid_no}
        ).fetchone()
        
        if not result:
            return jsonify({
                'success': True,
                'active_remedies': [],
                'completed_count': 0,
                'total_active': 0,
                'advisor': None,
                'has_advisor': False,
                'pending_referrals': 0,
                'message': 'No diagnosis found'
            })
        
        result_id = result[0]
        dominant_issues = result[1]
        severity = result[2]
        
        print(f"[Get Remedies] Latest Result_ID: {result_id}, Issues: {dominant_issues}")
        
        # Fetch active remedies from Student_Remedy_Assignment (pre-assigned by submit_deepdive)
        remedies_result = database.session.execute(
            text("""
                SELECT 
                    sra.Assignment_ID,
                    sra.Remedy_ID,
                    sra.Date_Assigned as Assigned_Date,
                    sra.Status,
                    sra.Completion_Date,
                    rl.Title,
                    rl.Description,
                    rl.Remedy_Type,
                    rl.Duration_Minutes,
                    rl.Resource_Link,
                    rl.Linked_Sub_Category_ID,
                    sra.Notes
                FROM Student_Remedy_Assignment sra
                JOIN Remedy_Library rl ON sra.Remedy_ID = rl.Remedy_ID
                WHERE sra.Result_ID = :result_id
                AND sra.Status IN ('Pending', 'In Progress')
                ORDER BY sra.Date_Assigned DESC
            """),
            {'result_id': result_id}
        ).fetchall()
        
        active_remedies = []
        for row in remedies_result:
            active_remedies.append({
                'Assignment_ID': row[0],
                'Remedy_ID': row[1],
                'Assigned_Date': row[2].strftime('%Y-%m-%d') if row[2] else None,
                'Status': row[3],
                'Completion_Date': row[4].strftime('%Y-%m-%d') if row[4] else None,
                'Title': row[5],
                'Description': row[6],
                'Remedy_Type': row[7],
                'Duration_Minutes': row[8],
                'Resource_Link': row[9],
                'Linked_Sub_Category_ID': row[10],
                'Notes': row[11]
            })
        
        print(f"[Get Remedies] Found {len(active_remedies)} active remedies for Result_ID {result_id}")
        
        # Get completed count
        completed_result = database.session.execute(
            text("""
                SELECT COUNT(*) as completed_count
                FROM Student_Remedy_Assignment
                WHERE Result_ID = :result_id AND Status = 'Completed'
            """),
            {'result_id': result_id}
        ).fetchone()
        completed_count = completed_result[0] if completed_result else 0
        
        # Get advisor info
        advisor_result = database.session.execute(
            text("""
                SELECT a.Advisor_ID, a.Full_Name, a.Email, a.Phone, 
                       a.Department, a.Specialization, a.Office_Location, a.Available_Hours
                FROM Students s
                LEFT JOIN Advisors a ON s.Advisor_ID = a.Advisor_ID
                WHERE s.Student_Arid_No = :arid
            """),
            {'arid': arid_no}
        ).fetchone()
        
        advisor_info = None
        if advisor_result and advisor_result[0]:
            advisor_info = {
                'advisor_id': advisor_result[0],
                'full_name': advisor_result[1],
                'email': advisor_result[2],
                'phone': advisor_result[3],
                'department': advisor_result[4],
                'specialization': advisor_result[5],
                'office_location': advisor_result[6],
                'available_hours': advisor_result[7]
            }
        
        # Get referral count
        referral_result = database.session.execute(
            text("""
                SELECT COUNT(*) as referral_count
                FROM Advisor_Referrals
                WHERE Student_Arid_No = :arid AND Status IN ('Pending', 'Scheduled')
            """),
            {'arid': arid_no}
        ).fetchone()
        referral_count = referral_result[0] if referral_result else 0
        
        response = {
            'success': True,
            'active_remedies': active_remedies,
            'completed_count': completed_count,
            'total_active': len(active_remedies),
            'advisor': advisor_info,
            'has_advisor': advisor_info is not None,
            'pending_referrals': referral_count
        }
        
        print(f"[Get Remedies] Returning: {len(active_remedies)} active, {completed_count} completed")
        
        return jsonify(response)
        
    except Exception as e:
        print(f"[Get Remedies ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/student/remedies/<assignment_id>/update', methods=['POST'])
def update_remedy_status(assignment_id):
    """Update remedy status in Student_Remedy_Assignment table"""
    try:
        data = request.get_json()
        new_status = data.get('status')
        
        if new_status not in ['In Progress', 'Completed', 'Pending', 'Skipped']:
            return jsonify({'success': False, 'message': 'Invalid status'}), 400
        
        database = get_db()
        
        if new_status == 'Completed':
            database.session.execute(
                text("""
                    UPDATE Student_Remedy_Assignment
                    SET Status = :status, Completion_Date = GETDATE()
                    WHERE Assignment_ID = :assignment_id
                """),
                {'status': new_status, 'assignment_id': assignment_id}
            )
        else:
            database.session.execute(
                text("""
                    UPDATE Student_Remedy_Assignment
                    SET Status = :status, Completion_Date = NULL
                    WHERE Assignment_ID = :assignment_id
                """),
                {'status': new_status, 'assignment_id': assignment_id}
            )
        
        database.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Remedy status updated to {new_status}'
        })
        
    except Exception as e:
        database.session.rollback()
        print(f"[Update Remedy ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500


@dashboard_bp.route('/student/remedies/<assignment_id>/delete', methods=['DELETE'])
def delete_remedy(assignment_id):
    """Remove a remedy assignment (mark as skipped)"""
    try:
        database = get_db()
        
        database.session.execute(
            text("""
                UPDATE Student_Remedy_Assignment
                SET Status = 'Skipped'
                WHERE Assignment_ID = :assignment_id
            """),
            {'assignment_id': assignment_id}
        )
        
        database.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Remedy removed from active list'
        })
        
    except Exception as e:
        database.session.rollback()
        return jsonify({'success': False, 'message': str(e)}), 500