from flask import Blueprint, jsonify, request
from config import db
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError  # ← ADD THIS IMPORT
from datetime import datetime, timedelta
import json

weekly_bp = Blueprint('weekly', __name__)

# ============================================
# CALCULATION FUNCTIONS (keep your existing ones)
# ============================================

def calculate_improvement(baseline, current):
    """Calculate improvement percentage"""
    if baseline is None or current is None or baseline == 0:
        return 0.0
    improvement = ((float(baseline) - float(current)) / float(baseline)) * 100
    return round(improvement, 2)

def get_recovery_status(overall_improvement, adherence_rate):
    """Determine recovery status and recommendation"""
    if overall_improvement >= 50:
        return 'Recovered', 'Treatment successful. Move to maintenance mode.'
    elif overall_improvement >= 20:
        return 'Improving', 'Continue current treatment plan. Great progress!'
    elif overall_improvement >= -10:
        if adherence_rate < 50:
            return 'Stable', 'Low adherence detected. Please follow your remedies more consistently.'
        else:
            return 'Stable', 'Progress is steady. Keep following your plan.'
    else:
        return 'Worsening', 'Alert: No significant improvement. Advisor notification recommended.'

def get_student_baseline(arid_no, database):
    """Get baseline from latest diagnosis"""
    result = database.session.execute(
        text("""
            SELECT TOP 1 
                Final_Stress_Percent,
                Final_Anxiety_Percent,
                Final_Depression_Percent
            FROM Diagnosis_Results
            WHERE Student_Arid_No = :arid
            ORDER BY Date_Taken DESC
        """),
        {'arid': arid_no}
    ).fetchone()
    
    if result:
        return {
            'stress': float(result[0]) if result[0] else 0,
            'anxiety': float(result[1]) if result[1] else 0,
            'depression': float(result[2]) if result[2] else 0,
            'overall': round((result[0] + result[1] + result[2]) / 3, 2) if all(r is not None for r in result) else 50.0
        }
    return {'stress': 50, 'anxiety': 50, 'depression': 50, 'overall': 50}

def get_current_session_number(arid_no, database):
    """Get latest session number"""
    result = database.session.execute(
        text("""
            SELECT TOP 1 Session_Number
            FROM Diagnosis_Results
            WHERE Student_Arid_No = :arid
            ORDER BY Date_Taken DESC
        """),
        {'arid': arid_no}
    ).fetchone()
    return result[0] if result else 1

def get_week_number(arid_no, session_number, database):
    """Calculate week number for this session"""
    result = database.session.execute(
        text("""
            SELECT COUNT(*) + 1 as Week_Number
            FROM Recovery_Tracking
            WHERE Student_Arid_No = :arid AND Session_Number = :session
        """),
        {'arid': arid_no, 'session': session_number}
    ).fetchone()
    return result[0] if result else 1

def get_weekly_adherence(arid_no, week_start, database):
    """Calculate adherence from daily checkins this week"""
    result = database.session.execute(
        text("""
            SELECT 
                COUNT(*) as total_days,
                SUM(CASE WHEN Remedies_Completed_Count > 0 THEN 1 ELSE 0 END) as days_with_remedies,
                SUM(Remedies_Completed_Count) as total_remedies
            FROM Daily_Checkins
            WHERE Student_Arid_No = :arid
            AND Checkin_Date >= :week_start
            AND Checkin_Date < DATEADD(day, 7, :week_start)
        """),
        {'arid': arid_no, 'week_start': week_start}
    ).fetchone()
    
    if result:
        total_days, days_with_remedies, total_remedies = result
        # FIX: Handle None from SUM() when no rows match
        total_remedies = total_remedies or 0
        days_with_remedies = days_with_remedies or 0
        expected_remedies = 7 * 3
        adherence = (total_remedies / expected_remedies * 100) if expected_remedies > 0 else 0
        return {
            'total_days': total_days,
            'days_active': days_with_remedies,
            'remedies_completed': total_remedies,
            'adherence_rate': round(min(adherence, 100), 2)
        }
    return {'total_days': 0, 'days_active': 0, 'remedies_completed': 0, 'adherence_rate': 0}
# ============================================
# SOFT CHECK FUNCTION
# ============================================

def has_completed_weekly_checkin(arid_no, database):
    """Check if student has already completed weekly check-in for current week"""
    try:
        today = datetime.now()
        week_start = today - timedelta(days=today.weekday())  # Monday
        week_end = week_start + timedelta(days=6)  # Sunday
        
        result = database.session.execute(
            text("""
                SELECT TOP 1 Week_ID, Week_Start_Date
                FROM Weekly_Checkins
                WHERE Student_Arid_No = :arid
                AND Week_Start_Date >= :week_start
                AND Week_Start_Date <= :week_end
                ORDER BY Week_Start_Date DESC
            """),
            {
                'arid': arid_no,
                'week_start': week_start.date(),
                'week_end': week_end.date()
            }
        ).fetchone()
        
        if result:
            days_until_next = (7 - today.weekday()) % 7
            if days_until_next == 0:
                days_until_next = 7
            
            next_available = today + timedelta(days=days_until_next)
            next_available = next_available.replace(hour=0, minute=0, second=0, microsecond=0)
            
            return {
                'has_completed': True,
                'week_id': result[0],
                'week_start': result[1].isoformat() if result[1] else None,
                'next_available_date': next_available.strftime('%Y-%m-%d'),
                'days_until_next': days_until_next,
                'message': f'Weekly check-in already completed for this week. Next available: {next_available.strftime("%A, %B %d")}'
            }
        
        return {
            'has_completed': False,
            'message': 'Weekly check-in available'
        }
        
    except Exception as e:
        print(f"[Weekly Check Error] {e}")
        return {'has_completed': False, 'error': str(e)}

# ============================================
# ENDPOINTS
# ============================================

@weekly_bp.route('/weekly-status/<arid_no>', methods=['GET'])
def get_weekly_status(arid_no):
    """Check if student can do weekly check-in this week"""
    try:
        status = has_completed_weekly_checkin(arid_no, db)
        return jsonify({
            'success': True,
            'can_checkin': not status['has_completed'],
            **status
        })
    except Exception as e:
        return jsonify({'success': False, 'message': str(e)}), 500

@weekly_bp.route('/questions/weekly', methods=['GET'])
def get_weekly_questions():
    """Get weekly questions from Weekly_Question_Bank"""
    try:
        result = db.session.execute(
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
        return jsonify({'success': False, 'message': str(e)}), 500

@weekly_bp.route('/submit-weekly', methods=['POST'])
def submit_weekly_checkin():
    """Submit weekly checkin - STRICTLY ONCE PER WEEK"""
    try:
        data = request.get_json()
        arid_no = data.get('arid_no')
        answers = data.get('answers', {})
        
        if not arid_no:
            return jsonify({'success': False, 'message': 'ARID required'}), 400
        
        print(f"\n[Weekly Checkin] ========================================")
        print(f"[Weekly Checkin] Student: {arid_no}")
        print(f"[Weekly Checkin] Raw Answers: {answers}")
        
        # ═══════════════════════════════════════════════════════════
        # STRICT CHECK: Has student already completed weekly check-in?
        # ═══════════════════════════════════════════════════════════
        today = datetime.now()
        week_start = today - timedelta(days=today.weekday())  # Monday
        week_end = week_start + timedelta(days=6)  # Sunday
        
        # Check for existing record
        existing = db.session.execute(
            text("""
                SELECT TOP 1 Week_ID, Week_Start_Date
                FROM Weekly_Checkins
                WHERE Student_Arid_No = :arid
                AND Week_Start_Date >= :week_start
                AND Week_Start_Date <= :week_end
            """),
            {
                'arid': arid_no,
                'week_start': week_start.date(),
                'week_end': week_end.date()
            }
        ).fetchone()
        
        if existing:
            # BLOCK - Already submitted this week
            days_until_next = (7 - today.weekday()) % 7 or 7
            next_monday = today + timedelta(days=days_until_next)
            
            print(f"[Weekly Checkin] ❌ BLOCKED - Already completed this week")
            print(f"[Weekly Checkin] Existing Week_ID: {existing[0]}")
            print(f"[Weekly Checkin] Next available: {next_monday.strftime('%Y-%m-%d')}")
            
            return jsonify({
                'success': False,
                'already_completed': True,
                'message': f'Weekly check-in already completed for this week (Week ID: {existing[0]}). Next available: {next_monday.strftime("%A, %B %d")}',
                'next_available_date': next_monday.strftime('%Y-%m-%d'),
                'days_until_next': days_until_next,
                'existing_week_id': existing[0]
            }), 409
        
        print(f"[Weekly Checkin] ✅ No existing record found - proceeding with insert")
        
        # Extract answers
        avg_mood = answers.get('Avg_Mood_Score') or answers.get('avg_mood_score') or answers.get('mood')
        productivity = answers.get('Productivity_Score') or answers.get('productivity_score') or answers.get('productivity')
        remedies_count = answers.get('Remedies_Followed_Count') or answers.get('remedies_followed_count') or answers.get('remedies')
        stressor_note = answers.get('Primary_Stressor_Note') or answers.get('primary_stressor_note') or answers.get('stressor')
        
        print(f"[Weekly Checkin] Extracted: Mood={avg_mood}, Productivity={productivity}, Remedies={remedies_count}, Stressor={stressor_note}")
        
        # Get baseline data
        baseline = get_student_baseline(arid_no, db)
        session_number = get_current_session_number(arid_no, db)
        
        # Calculate improvements (convert weekly inputs to stress/anxiety/depression estimates)
        # Weekly mood is inverse of stress (mood 10 = stress 0, mood 1 = stress 10)
        estimated_stress = 10 - (avg_mood or 5)
        estimated_anxiety = max(0, (10 - (productivity or 5)) * 1.2)  # Lower productivity = higher anxiety
        estimated_depression = max(0, (10 - (avg_mood or 5)) * 0.8)   # Lower mood = higher depression
        
        stress_improvement = calculate_improvement(baseline['stress'], estimated_stress * 10)  # Scale to percentage
        anxiety_improvement = calculate_improvement(baseline['anxiety'], estimated_anxiety * 10)
        depression_improvement = calculate_improvement(baseline['depression'], estimated_depression * 10)
        current_overall = round((estimated_stress + estimated_anxiety + estimated_depression) / 3 * 10, 2)
        overall_improvement = calculate_improvement(baseline['overall'], current_overall)
        
        adherence_data = get_weekly_adherence(arid_no, week_start, db)
        status, recommendation = get_recovery_status(overall_improvement, adherence_data['adherence_rate'])
        week_number = get_week_number(arid_no, session_number, db)
        
        print(f"[Weekly Checkin] Calculated: Stress={estimated_stress}, Anxiety={estimated_anxiety}, Depression={estimated_depression}")
        print(f"[Weekly Checkin] Improvements: Overall={overall_improvement}%, Status={status}")
        
        # ═══════════════════════════════════════════════════════════
        # INSERT ONLY (No UPDATE fallback)
        # ═══════════════════════════════════════════════════════════
        try:
            result = db.session.execute(
                text("""
                    INSERT INTO Weekly_Checkins 
                    (Student_Arid_No, Week_Start_Date, Avg_Mood_Score, Productivity_Score,
                     Remedies_Followed_Count, Primary_Stressor_Note,
                     Baseline_Stress, Baseline_Anxiety, Baseline_Depression,
                     Stress_Improvement, Anxiety_Improvement, Depression_Improvement, Overall_Improvement,
                     Recovery_Status, Recommended_Action)
                    OUTPUT INSERTED.Week_ID
                    VALUES (:arid, :week_start, :mood, :productivity, :remedies, :note,
                            :base_stress, :base_anxiety, :base_depression,
                            :stress_imp, :anxiety_imp, :depression_imp, :overall_imp,
                            :status, :recommendation)
                """),
                {
                    'arid': arid_no,
                    'week_start': week_start.date(),
                    'mood': avg_mood,
                    'productivity': productivity,
                    'remedies': remedies_count,
                    'note': stressor_note,
                    'base_stress': baseline['stress'],
                    'base_anxiety': baseline['anxiety'],
                    'base_depression': baseline['depression'],
                    'stress_imp': stress_improvement,
                    'anxiety_imp': anxiety_improvement,
                    'depression_imp': depression_improvement,
                    'overall_imp': overall_improvement,
                    'status': status,
                    'recommendation': recommendation
                }
            )
            
            week_id = result.fetchone()[0]
            print(f"[Weekly Checkin] ✅ INSERT successful - Week_ID: {week_id}")
            
        except IntegrityError as ie:
            # Database constraint blocked the insert (race condition)
            db.session.rollback()
            print(f"[Weekly Checkin] 🛡️ DATABASE CONSTRAINT BLOCKED: {str(ie)}")
            
            days_until_next = (7 - today.weekday()) % 7 or 7
            next_monday = today + timedelta(days=days_until_next)
            
            return jsonify({
                'success': False,
                'already_completed': True,
                'message': 'Weekly check-in already recorded for this week.',
                'next_available_date': next_monday.strftime('%Y-%m-%d'),
                'days_until_next': days_until_next,
                'blocked_by': 'database_constraint'
            }), 409
        
        # Insert into Recovery_Tracking
        db.session.execute(
            text("""
                MERGE Recovery_Tracking AS target
                USING (SELECT :arid as Student_Arid_No, :session as Session_Number, :week as Week_Number) AS source
                ON target.Student_Arid_No = source.Student_Arid_No 
                   AND target.Session_Number = source.Session_Number
                   AND target.Week_Number = source.Week_Number
                WHEN MATCHED THEN
                    UPDATE SET 
                        Week_Start_Date = :week_start,
                        Week_End_Date = :week_end,
                        Current_Stress = :stress,
                        Current_Anxiety = :anxiety,
                        Current_Depression = :depression,
                        Current_Overall = :current_overall,
                        Stress_Improvement = :stress_imp,
                        Anxiety_Improvement = :anxiety_imp,
                        Depression_Improvement = :depression_imp,
                        Overall_Improvement = :overall_imp,
                        Adherence_Rate = :adherence,
                        Status = :status,
                        Recommended_Action = :recommendation,
                        Weekly_Checkin_ID = :week_id
                WHEN NOT MATCHED THEN
                    INSERT (Student_Arid_No, Session_Number, Week_Number,
                            Week_Start_Date, Week_End_Date,
                            Baseline_Stress, Baseline_Anxiety, Baseline_Depression, Baseline_Overall,
                            Current_Stress, Current_Anxiety, Current_Depression, Current_Overall,
                            Stress_Improvement, Anxiety_Improvement, Depression_Improvement, Overall_Improvement,
                            Remedies_Assigned, Remedies_Completed, Adherence_Rate,
                            Status, Recommended_Action, Weekly_Checkin_ID)
                    VALUES (:arid, :session, :week,
                            :week_start, :week_end,
                            :base_stress, :base_anxiety, :base_depression, :base_overall,
                            :stress, :anxiety, :depression, :current_overall,
                            :stress_imp, :anxiety_imp, :depression_imp, :overall_imp,
                            :remedies_assigned, :remedies_completed, :adherence,
                            :status, :recommendation, :week_id);
            """),
            {
                'arid': arid_no,
                'session': session_number,
                'week': week_number,
                'week_start': week_start.date(),
                'week_end': week_end.date(),
                'base_stress': baseline['stress'],
                'base_anxiety': baseline['anxiety'],
                'base_depression': baseline['depression'],
                'base_overall': baseline['overall'],
                'stress': estimated_stress * 10,
                'anxiety': estimated_anxiety * 10,
                'depression': estimated_depression * 10,
                'current_overall': current_overall,
                'stress_imp': stress_improvement,
                'anxiety_imp': anxiety_improvement,
                'depression_imp': depression_improvement,
                'overall_imp': overall_improvement,
                'remedies_assigned': 21,
                'remedies_completed': adherence_data['remedies_completed'],
                'adherence': adherence_data['adherence_rate'],
                'status': status,
                'recommendation': recommendation,
                'week_id': week_id
            }
        )
        
        db.session.commit()
        
        print(f"[Weekly Checkin] ✅ SUCCESS - Committed to database")
        print(f"[Weekly Checkin] ========================================\n")
        
        return jsonify({
            'success': True,
            'message': 'Weekly check-in submitted successfully',
            'week_id': week_id,
            'recovery_report': {
                'week_number': week_number,
                'week_start': week_start.strftime('%Y-%m-%d'),
                'baseline': baseline,
                'current_scores': {
                    'stress': round(estimated_stress * 10, 1),
                    'anxiety': round(estimated_anxiety * 10, 1),
                    'depression': round(estimated_depression * 10, 1),
                    'overall': current_overall
                },
                'improvement': {
                    'stress': stress_improvement,
                    'anxiety': anxiety_improvement,
                    'depression': depression_improvement,
                    'overall': overall_improvement
                },
                'adherence': adherence_data,
                'status': status,
                'recommendation': recommendation,
                'next_available_date': (week_start + timedelta(days=7)).strftime('%Y-%m-%d'),
                'can_checkin_again': False
            }
        })
        
    except Exception as e:
        db.session.rollback()
        import traceback
        print(f"[Weekly Checkin ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500
    
@weekly_bp.route('/trend/<arid_no>', methods=['GET'])
def get_seven_day_trend(arid_no):
    """Get last 7 days of daily check-in data for the trend graph"""
    try:
        # Get last 7 days of data
        result = db.session.execute(
            text("""
                SELECT 
                    Checkin_Date,
                    Mood_Score,
                    Stress_Level,
                    Anxiety_Level,
                    Depression_Level,
                    Wellness_Score,
                    Severity
                FROM Daily_Checkins
                WHERE Student_Arid_No = :arid
                AND Checkin_Date >= DATEADD(day, -7, CAST(GETDATE() AS DATE))
                ORDER BY Checkin_Date ASC
            """),
            {'arid': arid_no}
        )
        
        trend = []
        for row in result:
            trend.append({
                'date': row[0].isoformat() if row[0] else None,
                'mood_score': float(row[1]) if row[1] else 0,
                'stress_level': float(row[2]) if row[2] else 0,
                'anxiety_level': float(row[3]) if row[3] else 0,
                'depression_level': float(row[4]) if row[4] else 0,
                'wellness_score': float(row[5]) if row[5] else 0,
                'severity': float(row[6]) if row[6] else 50,
            })
        
        return jsonify({
            'success': True,
            'trend': trend,
            'days_available': len(trend)
        })
        
    except Exception as e:
        import traceback
        print(f"[Trend ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@weekly_bp.route('/recovery-chart/<arid_no>', methods=['GET'])
def get_weekly_recovery_chart(arid_no):
    """Get weekly recovery trend data"""
    try:
        baseline = get_student_baseline(arid_no, db)
        session_number = get_current_session_number(arid_no, db)
        
        result = db.session.execute(
            text("""
                SELECT 
                    Week_Number,
                    Week_Start_Date,
                    Baseline_Overall,
                    Current_Overall,
                    Overall_Improvement,
                    Adherence_Rate,
                    Status,
                    Stress_Improvement,
                    Anxiety_Improvement,
                    Depression_Improvement
                FROM Recovery_Tracking
                WHERE Student_Arid_No = :arid
                ORDER BY Week_Number ASC
            """),
            {'arid': arid_no}
        )
        
        weekly_data = []
        for row in result:
            week_num = row[0]
            week_start = row[1]
            base_overall = float(row[2]) if row[2] else baseline['overall']
            current_overall = float(row[3]) if row[3] else base_overall
            improvement = float(row[4]) if row[4] else 0
            adherence = float(row[5]) if row[5] else 0
            status = row[6] or 'Unknown'
            
            wellness_score = 100 - current_overall
            
            color_map = {
                'Recovered': 'green',
                'Improving': 'lightgreen',
                'Stable': 'yellow',
                'Worsening': 'orange'
            }
            
            weekly_data.append({
                'week_number': week_num,
                'week_start': week_start.strftime('%Y-%m-%d') if week_start else None,
                'wellness_score': round(wellness_score, 1),
                'baseline': round(base_overall, 1),
                'improvement': round(improvement, 1),
                'improvement_percent': round((improvement / base_overall) * 100, 1) if base_overall > 0 else 0,
                'status': status,
                'calendar_color': color_map.get(status, 'grey'),
                'adherence_rate': round(adherence, 1),
                'components': {
                    'stress_improvement': float(row[7]) if row[7] else 0,
                    'anxiety_improvement': float(row[8]) if row[8] else 0,
                    'depression_improvement': float(row[9]) if row[9] else 0
                }
            })
        
        if len(weekly_data) >= 2:
            first = weekly_data[0]['wellness_score']
            last = weekly_data[-1]['wellness_score']
            if last > first + 5:
                trend = 'improving'
            elif last < first - 5:
                trend = 'worsening'
            else:
                trend = 'stable'
        else:
            trend = 'insufficient_data'
        
        return jsonify({
            'success': True,
            'baseline_session': session_number,
            'baseline_score': round(baseline['overall'], 1),
            'current_week': len(weekly_data),
            'weekly_data': weekly_data,
            'trend': trend,
            'summary': {
                'total_weeks': len(weekly_data),
                'avg_improvement': round(sum(w['improvement'] for w in weekly_data) / len(weekly_data), 1) if weekly_data else 0,
                'best_week': max(weekly_data, key=lambda x: x['wellness_score'])['week_number'] if weekly_data else None,
                'latest_score': weekly_data[-1]['wellness_score'] if weekly_data else None,
                'avg_adherence': round(sum(w['adherence_rate'] for w in weekly_data) / len(weekly_data), 1) if weekly_data else 0
            }
        })
        
    except Exception as e:
        import traceback
        print(f"[Weekly Recovery Chart ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500

@weekly_bp.route('/weekly-checkins/<arid_no>', methods=['GET'])
def get_weekly_checkins(arid_no):
    """Get all weekly checkins with recovery data"""
    try:
        result = db.session.execute(
            text("""
                SELECT 
                    w.Week_ID,
                    w.Week_Start_Date,
                    w.Current_Stress_Level,
                    w.Current_Anxiety_Level,
                    w.Current_Depression_Level,
                    w.Baseline_Stress,
                    w.Baseline_Anxiety,
                    w.Baseline_Depression,
                    w.Stress_Improvement,
                    w.Anxiety_Improvement,
                    w.Depression_Improvement,
                    w.Overall_Improvement,
                    w.Recovery_Status,
                    w.Recommended_Action,
                    w.Remedies_Followed_Count,
                    r.Adherence_Rate,
                    r.Week_Number
                FROM Weekly_Checkins w
                LEFT JOIN Recovery_Tracking r ON w.Week_ID = r.Weekly_Checkin_ID
                WHERE w.Student_Arid_No = :arid
                ORDER BY w.Week_Start_Date DESC
            """),
            {'arid': arid_no}
        )
        
        checkins = []
        for row in result:
            checkins.append({
                'Week_ID': row[0],
                'Week_Start_Date': row[1].isoformat() if row[1] else None,
                'Current_Stress_Level': row[2],
                'Current_Anxiety_Level': row[3],
                'Current_Depression_Level': row[4],
                'Baseline_Stress': float(row[5]) if row[5] else 0,
                'Baseline_Anxiety': float(row[6]) if row[6] else 0,
                'Baseline_Depression': float(row[7]) if row[7] else 0,
                'Stress_Improvement': float(row[8]) if row[8] else 0,
                'Anxiety_Improvement': float(row[9]) if row[9] else 0,
                'Depression_Improvement': float(row[10]) if row[10] else 0,
                'Overall_Improvement': float(row[11]) if row[11] else 0,
                'Recovery_Status': row[12],
                'Recommended_Action': row[13],
                'Remedies_Followed_Count': row[14],
                'Adherence_Rate': float(row[15]) if row[15] else 0,
                'Week_Number': row[16]
            })
        
        return jsonify(checkins)
        
    except Exception as e:
        import traceback
        print(f"[Weekly Checkins ERROR] {traceback.format_exc()}")
        return jsonify({'success': False, 'message': str(e)}), 500