# db.py
import mysql.connector
from mysql.connector import Error

def get_db_connection():
    try:
        return mysql.connector.connect(
            host='localhost',
            user='root',
            password='MySQLPass1488',
            database='scanbox_db_v2',
            use_pure=True
        )
    except Error as e:
        print("❌ DB connection:", e)
        return None