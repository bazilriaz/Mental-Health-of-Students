from flask import Blueprint, jsonify, request
from config import db
from datetime import datetime, timedelta
import calendar

recovery_bp = Blueprint('recovery', __name__)

@recovery_bp.route('/recovery-chart/<arid_no>', methods=['GET'])
def get_recovery_chart(arid_no):
    """
    Get weekly recovery trend data comparing daily scores to baseline
    """
    try:
        connection = db.engine.raw_connection()
        cursor = connection.cursor()

        # Get the latest session baseline
        cursor.execute("""
            SELECT TOP 1 Session_Number, Final_Stress_Percent, Final_Anxiety_Percent, 
                   Final_Depression_Percent, Date_Taken
            FROM Diagnosis_Results 
            WHERE Student_Arid_No = ? 
            ORDER BY Session_Number DESC
        """, (arid_no,))

        baseline_session = cursor.fetchone()

        if not baseline_session:
            cursor.close()
            connection.close()
            return jsonify({
                'success': True,
                'baseline_session': None,
                'baseline_score': 46.0,
                'weekly_data': [],
                'trend': 'no_data'
            })

        # Calculate overall baseline from stress + anxiety + depression
        stress = float(baseline_session[1] or 0)
        anxiety = float(baseline_session[2] or 0)
        depression = float(baseline_session[3] or 0)
        baseline = (stress + anxiety + depression) / 3
        session_num = baseline_session[0]

        # Get daily checkins aggregated by week
        cursor.execute("""
            SELECT 
                CAST(Checkin_Date AS DATE) as checkin_date,
                Mood_Score,
                Stress_Level,
                Sleep_Hours
            FROM Daily_Checkins 
            WHERE Student_Arid_No = ? 
              AND Checkin_Date >= DATEADD(WEEK, -12, GETDATE())
            ORDER BY Checkin_Date ASC
        """, (arid_no,))

        daily_rows = cursor.fetchall()

        if not daily_rows:
            cursor.close()
            connection.close()
            return jsonify({
                'success': True,
                'baseline_session': session_num,
                'baseline_score': round(baseline, 1),
                'weekly_data': [],
                'trend': 'no_checkins'
            })

        # Aggregate daily data by week
        from collections import defaultdict
        import datetime as dt

        weeks = defaultdict(list)
        for row in daily_rows:
            date = row[0]
            if isinstance(date, str):
                date = dt.datetime.strptime(date, '%Y-%m-%d').date()

            week_key = date.isocalendar()[:2]
            weeks[week_key].append(row)

        weekly_data = []
        for i, (week_key, days) in enumerate(sorted(weeks.items())):
            avg_mood = sum(d[1] or 5 for d in days) / len(days)
            avg_stress = sum(d[2] or 5 for d in days) / len(days)
            avg_sleep = sum(d[3] or 7 for d in days) / len(days)

            mood_score = (avg_mood / 10) * 100
            stress_score = (1 - avg_stress / 10) * 100
            sleep_score = max(0, 100 - abs(avg_sleep - 7.5) * 20)

            # Wellness with available columns only (mood, stress, sleep)
            wellness = (
                mood_score * 0.40 +
                stress_score * 0.35 +
                sleep_score * 0.25
            )

            improvement = wellness - baseline

            year, week = week_key
            week_start = dt.datetime.strptime(f'{year}-W{week}-1', '%G-W%V-%u').date()

            weekly_data.append({
                'week_number': i + 1,
                'week_start': week_start.isoformat(),
                'wellness_score': round(wellness, 1),
                'baseline': round(baseline, 1),
                'improvement': round(improvement, 1),
                'improvement_percent': round((improvement / baseline) * 100, 1) if baseline > 0 else 0,
                'status': _get_status(improvement),
                'checkin_count': len(days),
                'components': {
                    'mood': round(mood_score, 1),
                    'stress': round(stress_score, 1),
                    'sleep': round(sleep_score, 1)
                }
            })

        cursor.close()
        connection.close()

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
            'baseline_session': session_num,
            'baseline_score': round(baseline, 1),
            'current_week': len(weekly_data),
            'weekly_data': weekly_data,
            'trend': trend,
            'summary': {
                'total_weeks': len(weekly_data),
                'avg_improvement': round(sum(w['improvement'] for w in weekly_data) / len(weekly_data), 1) if weekly_data else 0,
                'best_week': max(weekly_data, key=lambda x: x['wellness_score'])['week_number'] if weekly_data else None,
                'latest_score': weekly_data[-1]['wellness_score'] if weekly_data else None
            }
        })

    except Exception as e:
        print(f"Error in recovery chart: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'message': str(e)
        }), 500


@recovery_bp.route('/calendar/<arid_no>', methods=['GET'])
def get_calendar(arid_no):
    """
    Get calendar data with daily status colors for recovery tracking
    """
    try:
        month = request.args.get('month', datetime.now().month, type=int)
        year = request.args.get('year', datetime.now().year, type=int)

        connection = db.engine.raw_connection()
        cursor = connection.cursor()

        # Get baseline for comparison
        cursor.execute("""
            SELECT TOP 1 Final_Stress_Percent, Final_Anxiety_Percent, Final_Depression_Percent
            FROM Diagnosis_Results 
            WHERE Student_Arid_No = ? 
            ORDER BY Session_Number DESC
        """, (arid_no,))

        result = cursor.fetchone()
        if result:
            stress = float(result[0] or 0)
            anxiety = float(result[1] or 0)
            depression = float(result[2] or 0)
            baseline = (stress + anxiety + depression) / 3
        else:
            baseline = 46.0

        # Get daily checkins for the month
        start_date = f"{year}-{month:02d}-01"
        if month == 12:
            end_date = f"{year + 1}-01-01"
        else:
            end_date = f"{year}-{month + 1:02d}-01"

        cursor.execute("""
            SELECT 
                CAST(Checkin_Date AS DATE) as date,
                Mood_Score,
                Stress_Level,
                Sleep_Hours
            FROM Daily_Checkins 
            WHERE Student_Arid_No = ? 
              AND Checkin_Date >= ? 
              AND Checkin_Date < ?
            ORDER BY Checkin_Date ASC
        """, (arid_no, start_date, end_date))

        rows = cursor.fetchall()
        cursor.close()
        connection.close()

        # Build calendar data
        calendar_data = {}
        for row in rows:
            date_str = row[0].isoformat() if hasattr(row[0], 'isoformat') else str(row[0])

            mood = float(row[1] or 5)
            stress = float(row[2] or 5)
            sleep = float(row[3] or 7)

            # Wellness with available columns only
            wellness = (
                (mood / 10) * 40 +
                (1 - stress / 10) * 35 +
                max(0, 1 - abs(sleep - 7.5) / 3) * 25
            )

            improvement = wellness - baseline

            status, color = _get_calendar_status(improvement, wellness)

            calendar_data[date_str] = {
                'wellness_score': round(wellness, 1),
                'baseline': round(baseline, 1),
                'improvement': round(improvement, 1),
                'status': status,
                'color': color,
                'mood': mood,
                'stress': stress,
                'sleep': sleep
            }

        return jsonify({
            'success': True,
            'baseline': round(baseline, 1),
            'month': month,
            'year': year,
            'calendar': calendar_data,
            'days_logged': len(calendar_data)
        })

    except Exception as e:
        print(f"Error in calendar: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'message': str(e)
        }), 500


def _get_status(improvement):
    """Get status text based on improvement vs baseline"""
    if improvement >= 10:
        return 'excellent'
    elif improvement >= 5:
        return 'good'
    elif improvement >= -5:
        return 'stable'
    elif improvement >= -10:
        return 'concerning'
    else:
        return 'critical'


def _get_calendar_status(improvement, wellness):
    """Get calendar color status based on improvement and absolute wellness"""
    if improvement >= 5:
        return 'green', '#4CAF50'
    elif improvement >= 0:
        return 'lightgreen', '#81C784'
    elif improvement >= -5:
        return 'yellow', '#FFD54F'
    elif improvement >= -10:
        return 'orange', '#FFB74D'
    else:
        return 'red', '#E57373'