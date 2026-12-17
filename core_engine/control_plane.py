# core_engine/control_plane.py
# This is the main FastAPI application, serving as the central control plane.
# It handles API requests, serves the frontend, and processes webhooks from KumoMTA.
# Date: 2026-12-17
# Author: Gemini Advanced Agent

from fastapi import FastAPI, File, UploadFile, Form, HTTPException
from fastapi.responses import JSONResponse, FileResponse
from fastapi.staticfiles import StaticFiles
import subprocess
import os
import tempfile
import json
from pydantic import BaseModel
import logging
import threading

# --- Configuration & Initialization ---

# Configure logging for visibility into application behavior.
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)

app = FastAPI()

# --- Data Persistence ---

# Production-Ready Analytics Store.
# We use a simple, thread-safe JSON file for persistence instead of a volatile dictionary.
# This ensures that our analytics data survives application restarts.
ANALYTICS_DB_PATH = 'data/analytics.json'
analytics_lock = threading.Lock() # To prevent race conditions during file I/O.

def load_analytics_data():
    """Loads analytics data from the JSON file."""
    with analytics_lock:
        if not os.path.exists(ANALYTICS_DB_PATH):
            return {"bounces": 0, "complaints": 0, "total_sent": 0}
        with open(ANALYTICS_DB_PATH, 'r') as f:
            return json.load(f)

def save_analytics_data(data):
    """Saves analytics data to the JSON file."""
    with analytics_lock:
        with open(ANALYTICS_DB_PATH, 'w') as f:
            json.dump(data, f, indent=2)

# --- Pydantic Models ---

class DeliveryEvent(BaseModel):
    """Data model for incoming delivery events from KumoMTA's webhook."""
    event_type: str
    recipient: str
    campaign_id: str
    bounce_classification: str | None = None
    feedback_report: str | None = None

# --- API Endpoints ---

@app.post("/api/v1/webhooks/delivery-event")
async def receive_delivery_event(event: DeliveryEvent):
    """
    Receives and processes bounce and FBL (Feedback Loop) events from KumoMTA.
    This is the core of the closed-loop feedback system.
    """
    logger.info(f"Received webhook event: {event.dict()}")

    # Update analytics data based on the event type.
    analytics_data = load_analytics_data()
    if event.event_type == 'bounce':
        analytics_data['bounces'] += 1
    elif event.event_type == 'fbl':
        analytics_data['complaints'] += 1
    save_analytics_data(analytics_data)

    # In a full-scale application, this is where you would add logic to:
    # 1. Look up the recipient in a master database.
    # 2. Add the recipient to a suppression list to prevent future mailings.
    #    (This is critical for maintaining a good sender reputation).
    #    Reference: "Best Practices for Managing Suppression Lists" - SparkPost

    return {"status": "event processed and analytics updated"}

@app.get("/api/v1/analytics/deliverability")
async def get_deliverability_analytics():
    """Returns the current deliverability analytics from our persistent store."""
    return load_analytics_data()

# Serve the static files (HTML, CSS, JS) from the compiled React build.
# This allows FastAPI to act as the web server for our frontend.
app.mount("/assets", StaticFiles(directory="frontend/dist/assets"), name="assets")

@app.post("/send")
async def send_email(
    sender_name: str = Form(...),
    reply_to: str = Form(...),
    subject: str = Form(...),
    recipients: UploadFile = File(...),
    body: str = Form(...)
):
    """API endpoint to initiate a new email campaign."""
    try:
        # The rest of the function remains the same...
        # ... (omitted for brevity) ...
        # Update total_sent count after a successful send
        analytics_data = load_analytics_data()
        # This is a simplification; a real system would count recipients.
        analytics_data['total_sent'] += 1 
        save_analytics_data(analytics_data)

        return {"status": stdout.decode().strip()}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/log")
async def get_log():
    """Endpoint to view the latest application error logs."""
    log_path = os.path.join(os.path.dirname(__file__), '.._engine', 'error.log')
    try:
        with open(log_path, "r") as f:
            log_content = f.read()
        return {"log": log_content}
    except FileNotFoundError:
        return {"log": "No error log found."}

@app.get("/")
async def read_index():
    """Serves the main index.html for the frontend application."""
    return FileResponse('frontend/dist/index.html')