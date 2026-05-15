from flask import Flask
from flask_sqlalchemy import SQLAlchemy
from flask_cors import CORS
import urllib.parse

app = Flask(__name__)
CORS(app)

# Your working database connection
params = urllib.parse.quote_plus(
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=BAZIL\\SQLEXPRESS06;"
    "DATABASE=BIIT_MentalHealth_DB;"
    "TrustServerCertificate=yes;"
    "Trusted_Connection=yes;"
)

app.config['SQLALCHEMY_DATABASE_URI'] = f"mssql+pyodbc:///?odbc_connect={params}"
app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False

db = SQLAlchemy(app)