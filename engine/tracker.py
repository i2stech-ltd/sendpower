import sqlite3
import base64
from flask import Flask, request, redirect, abort

app = Flask(__name__)

# --- Database Setup ---
DB_FILE = '/opt/turnkey-mailer/data/tracker.db'

def init_db():
    with sqlite3.connect(DB_FILE) as conn:
        cursor = conn.cursor()
        # Table for click tracking
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS clicks (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
                recipient_id TEXT,
                send_id TEXT,
                target_url TEXT NOT NULL
            )
        ''')
        # Table for open tracking
        cursor.execute('''
            CREATE TABLE IF NOT EXISTS opens (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
                recipient_id TEXT,
                send_id TEXT
            )
        ''')
        conn.commit()

# --- Tracking Pixel ---
# A 1x1 transparent GIF
PIXEL_B64 = "R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw=="
PIXEL_DATA = base64.b64decode(PIXEL_B64)

@app.route('/track/open/<tracking_id>')
def track_open(tracking_id):
    """Logs an email open event."""
    try:
        # The tracking_id can be used to correlate the open event
        # For now, we just log the event. A more advanced implementation
        # would decode the ID to get recipient/send info.
        send_id, recipient_id = tracking_id.split('.')

        with sqlite3.connect(DB_FILE) as conn:
            cursor = conn.cursor()
            cursor.execute("INSERT INTO opens (send_id, recipient_id) VALUES (?, ?)", (send_id, recipient_id))
            conn.commit()

    except Exception as e:
        # Fail silently so the image still loads
        app.logger.error(f"Error tracking open: {e}")

    return PIXEL_DATA, 200, {'Content-Type': 'image/gif'}

@app.route('/track/click/<tracking_id>')
def track_click(tracking_id):
    """Logs a click and redirects to the target URL."""
    target_url = request.args.get('url')
    if not target_url:
        return abort(400, 'Missing target URL')

    try:
        # Decode the URL-safe base64 encoded URL
        decoded_url = base64.urlsafe_b64decode(target_url.encode()).decode()
        send_id, recipient_id = tracking_id.split('.')

        with sqlite3.connect(DB_FILE) as conn:
            cursor = conn.cursor()
            cursor.execute("INSERT INTO clicks (send_id, recipient_id, target_url) VALUES (?, ?, ?)", (send_id, recipient_id, decoded_url))
            conn.commit()

        return redirect(decoded_url)

    except Exception as e:
        app.logger.error(f"Error tracking click: {e}")
        # If something goes wrong, still try to redirect the user
        if 'decoded_url' in locals() and decoded_url:
            return redirect(decoded_url)
        return abort(500)

if __name__ == '__main__':
    init_db()
    # Use a production-ready WSGI server like Gunicorn or uWSGI in a real deployment
    app.run(host='0.0.0.0', port=8081)