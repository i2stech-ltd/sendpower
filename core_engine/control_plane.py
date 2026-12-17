from fastapi import FastAPI, File, UploadFile, Form, HTTPException
from fastapi.responses import JSONResponse, FileResponse
from fastapi.staticfiles import StaticFiles
import subprocess
import os
import tempfile
import json
from pydantic import BaseModel
import logging

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI()

class DeliveryEvent(BaseModel):
    event_type: str
    recipient: str
    campaign_id: str
    bounce_classification: str | None = None
    feedback_report: str | None = None

@app.post("/api/v1/webhooks/delivery-event")
async def receive_delivery_event(event: DeliveryEvent):
    """Receives bounce and FBL events from KumoMTA."""
    logger.info(f"Received webhook event: {event.dict()}")
    
    # In a real application, you would add logic here to:
    # 1. Look up the recipient in your database.
    # 2. Mark the recipient as 'bounced' or 'complained'.
    # 3. Exclude them from future mailings.
    # 4. Store the event data for analytics.
    
    print(f"[WEBHOOK RECEIVED] Event: {event.event_type}, Recipient: {event.recipient}, Campaign: {event.campaign_id}")
    
    return {"status": "event received"}

# This is a placeholder for the deliverability analytics data
# In a real app, this would come from a database.
DELIVERABILITY_DATA = {
    "bounces": 12,
    "complaints": 2,
    "total_sent": 1000,
}

@app.get("/api/v1/analytics/deliverability")
async def get_deliverability_analytics():
    """Returns deliverability analytics for the frontend."""
    return DELIVERABILITY_DATA

# Serve the static files from the React build
app.mount("/assets", StaticFiles(directory="frontend/dist/assets"), name="assets")

@app.post("/send")
async def send_email(
    sender_name: str = Form(...),
    reply_to: str = Form(...),
    subject: str = Form(...),
    recipients: UploadFile = File(...),
    body: str = Form(...)
):
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix=".html", mode="w", encoding="utf-8") as tmp_body:
            tmp_body.write(body)
            body_filepath = tmp_body.name

        with tempfile.NamedTemporaryFile(delete=False, suffix=os.path.splitext(recipients.filename)[1]) as tmp_recipients:
            content = await recipients.read()
            tmp_recipients.write(content)
            recipients_filepath = tmp_recipients.name

        campaign_data = {
            "sender_name": sender_name,
            "reply_to": reply_to,
            "subject": subject,
            "recipients_file": recipients_filepath,
            "body_file": body_filepath
        }

        with tempfile.NamedTemporaryFile(delete=False, suffix=".json", mode="w", encoding="utf-8") as tmp_campaign:
            json.dump(campaign_data, tmp_campaign)
            campaign_filepath = tmp_campaign.name

        process = subprocess.Popen(
            ["py", "core_engine/sender_worker.py", "--campaign", campaign_filepath],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE
        )
        stdout, stderr = process.communicate()

        os.unlink(body_filepath)
        os.unlink(recipients_filepath)
        os.unlink(campaign_filepath)

        if process.returncode != 0:
            error_message = stderr.decode().strip()
            # Use a more specific check for the sendmail not found error
            if "/usr/sbin/sendmail not found" in error_message:
                 return JSONResponse(status_code=500, content={"detail": "Configuration Error: The application is not correctly configured to send emails. Please ensure a mail server (like Postfix) is installed and configured on your VPS."})
            return JSONResponse(status_code=500, content={"detail": f"Mailing Engine Error: {error_message}"})

        return {"status": stdout.decode().strip()}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/log")
async def get_log():
    log_path = os.path.join(os.path.dirname(__file__), '.._engine', 'error.log')
    try:
        with open(log_path, "r") as f:
            log_content = f.read()
        return {"log": log_content}
    except FileNotFoundError:
        return {"log": "No error log found."}

@app.get("/")
async def read_index():
    return FileResponse('frontend/dist/index.html')