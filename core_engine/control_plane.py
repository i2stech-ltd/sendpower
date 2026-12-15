from fastapi import FastAPI, BackgroundTasks
import subprocess
import os

app = FastAPI()

def run_sender_worker():
    # Get the absolute path to the sender_worker.py script
    script_path = os.path.join(os.path.dirname(__file__), 'sender_worker.py')
    subprocess.run(['python', script_path])

@app.post("/send")
def send_emails(background_tasks: BackgroundTasks):
    background_tasks.add_task(run_sender_worker)
    return {"status": "Email sending process initiated in the background."}