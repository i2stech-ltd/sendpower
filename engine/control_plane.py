# SendPower - Control Plane
# This service will be the core orchestrator for the SendPower platform.

from flask import Flask, request, jsonify

app = Flask(__name__)

@app.route('/send', methods=['POST'])
def send_campaign():
    # This will be the entry point for starting a new campaign.
    # It will eventually handle queuing, validation, and orchestration.
    return jsonify({"status": "Campaign received. Orchestration not yet implemented."}), 202

if __name__ == '__main__':
    # For now, we will run this as a simple Flask app.
    # In the future, this will be a production-grade WSGI server.
    app.run(host='0.0.0.0', port=5000, debug=True)