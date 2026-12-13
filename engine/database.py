
import sqlite3
import os

# Database is stored in the data directory inside the project root
DB_PATH = os.path.join(os.path.dirname(os.path.dirname(__file__)), 'data', 'suppressions.db')

def get_db_connection():
    """Establishes a connection to the SQLite database."""
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    """Initializes the database and creates the suppression_list table if it doesn't exist."""
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS suppression_list (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT NOT NULL UNIQUE,
            reason TEXT NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ''')
    conn.commit()
    conn.close()

def add_to_suppression_list(email_address, reason):
    """Adds an email address to the suppression list.

    Args:
        email_address (str): The email address to suppress.
        reason (str): The reason for suppression (e.g., 'hard_bounce', 'spam_complaint').
    """
    conn = get_db_connection()
    try:
        conn.execute(
            'INSERT INTO suppression_list (email, reason) VALUES (?, ?)',
            (email_address.lower(), reason)
        )
        conn.commit()
    except sqlite3.IntegrityError:
        # Email already exists in the list, which is fine.
        pass
    finally:
        conn.close()

def is_suppressed(email_address):
    """Checks if an email address is on the suppression list.

    Args:
        email_address (str): The email address to check.

    Returns:
        bool: True if the email is suppressed, False otherwise.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute(
        'SELECT 1 FROM suppression_list WHERE email = ?',
        (email_address.lower(),)
    )
    result = cursor.fetchone()
    conn.close()
    return result is not None