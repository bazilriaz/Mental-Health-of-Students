from config import app, db
from screens.login import login_bp
from screens.profile import profile_bp
from screens.questions import questions_bp
from screens.dashboard import dashboard_bp
from screens.weekly import weekly_bp
from screens.daily import daily_questions_bp   # ✅ CORRECT
from screens.remedies import remedies_bp
from screens.recovery import recovery_bp
from screens.advisor import advisor_bp
from screens.advisor_meetings import advisor_meetings_bp
from screens.notifications import notifications_bp
from screens.external_referrals import external_referrals_bp 
from screens.admin_profile_questions import admin_profile_bp
from screens.signup import signup_bp  
from screens.admin_advisors import admin_advisors_bp
from screens.backend_api import session_feedback_bp
from screens.admin_professionals import admin_professionals_bp
from screens.student_card import student_card_bp

app.register_blueprint(admin_profile_bp)
app.register_blueprint(login_bp, url_prefix='/api')
app.register_blueprint(signup_bp, url_prefix='/api') 
app.register_blueprint(profile_bp, url_prefix='/api')
app.register_blueprint(questions_bp, url_prefix='/api')
app.register_blueprint(dashboard_bp, url_prefix='/api')
app.register_blueprint(weekly_bp, url_prefix='/api')
app.register_blueprint(daily_questions_bp, url_prefix='/api')   # ✅ CORRECT
app.register_blueprint(external_referrals_bp)  # ✅ NO url_prefix here!
app.register_blueprint(remedies_bp, url_prefix='/api')
app.register_blueprint(recovery_bp, url_prefix='/api')
app.register_blueprint(advisor_bp, url_prefix='/api')
app.register_blueprint(advisor_meetings_bp, url_prefix='/api')
app.register_blueprint(notifications_bp, url_prefix='/api')
app.register_blueprint(admin_advisors_bp, url_prefix='/api')
app.register_blueprint(session_feedback_bp)
app.register_blueprint(admin_professionals_bp)
app.register_blueprint(student_card_bp)



if __name__ == '__main__':
    print("Starting BIIT Mental Health Server...")
    print("Registered routes:")
    for rule in app.url_map.iter_rules():
        if 'static' not in rule.endpoint:
            print(f"  {rule.methods} {rule.rule}")
    
    app.run(debug=True, host='0.0.0.0', port=5000)