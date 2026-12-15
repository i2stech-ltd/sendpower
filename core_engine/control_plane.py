from fastapi import FastAPI, BackgroundTasks, File, UploadFile, Form
from fastapi.middleware.cors import CORSMiddleware
import subprocess
import os
import tempfile

app = FastAPI()

# CORS configuration
origins = [
    "http://localhost:5173",
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

def run_sender_worker_with_args(sender_name, reply_to, subject, recipients_path, body_path):
    script_path = os.path.join(os.path.dirname(__file__), 'sender_worker.py')
    subprocess.run([
        'python', script_path, 
        '--sender-name', sender_name, 
        '--reply-to', reply_to, 
        '--subject', subject, 
        '--recipients', recipients_path, 
        '--body', body_path
    ])

@app.post("/send")
async def send_emails(
    background_tasks: BackgroundTasks,
    sender_name: str = Form(...),
    reply_to: str = Form(...),
    subject: str = Form(...),
    recipients: UploadFile = File(...),
    body: str = Form(...)
):
    # Save the uploaded files to temporary files
    with tempfile.NamedTemporaryFile(delete=False, mode='w', suffix='.txt') as recipients_file:
        recipients_content = await recipients.read()
        recipients_file.write(recipients_content.decode('utf-8'))
        recipients_path = recipients_file.name

    with tempfile.NamedTemporaryFile(delete=False, mode='w', suffix='.html') as body_file:
        body_file.write(body)
        body_path = body_file.name

    background_tasks.add_task(run_sender_worker_with_args, sender_name, reply_to, subject, recipients_path, body_path)
    return {"status": "Email sending process initiated with provided details."}

@app.get("/log")
def get_log():
    log_path = os.path.join(os.path.dirname(os.path.dirname(__file__)), 'error.log')
    if os.path.exists(log_path):
        with open(log_path, "r") as f:
            return {"log": f.read()}
    return {"log": "No error log found."}