# SendPower - Control Plane
# This service will be the core orchestrator for the SendPower platform.

from flask import Flask, request, jsonify

app = Flask(__name__)

@app.route('/send', methods=['POST'])
def send_campaign():
    # --- Pillar 1: Suppression List Filter ---
    print("[CONTROL PLANE] Applying suppression list filter...")
    try:
        with open('recipients.txt') as f:
            recipients = set(l.strip() for l in f)
    except FileNotFoundError:
        recipients = set()

    try:
        with open('suppression_list.txt') as f:
            suppression = set(l.strip() for l in f)
    except FileNotFoundError:
        suppression = set()

    final_list = {email for email in (recipients - suppression) if '@' in email}
    
    original_count = len(recipients)
    final_count = len(final_list)
    suppressed_count = original_count - final_count

    print(f"[CONTROL PLANE] Suppressed {suppressed_count} emails. Proceeding with {final_count} recipients.")

    return jsonify({"status": "Suppression list applied.", "final_count": final_count}), 200

if __name__ == '__main__':
    # For now, we will run this as a simple Flask app.
    # In the future, this will be a production-grade WSGI server.
    app.run(host='0.0.0.0', port=5000, debug=True)