
import os
import subprocess
import sys
import requests

PORTABLE_PYTHON_DIR = "python-embed"
PORTABLE_PYTHON_EXE = os.path.join(PORTABLE_PYTHON_DIR, "python.exe")
VENV_DIR = "venv_clean"
GET_PIP_URL = "https://bootstrap.pypa.io/get-pip.py"
GET_PIP_SCRIPT = "get-pip.py"

def run_launch():
    """
    Uses the portable Python to create a clean virtual environment and install dependencies.
    This is a multi-stage process that first ensures pip and virtualenv are available.
    """
    if not os.path.exists(PORTABLE_PYTHON_EXE):
        print(f"[LAUNCH] ERROR: Portable Python not found at '{PORTABLE_PYTHON_EXE}'.", file=sys.stderr)
        print("[LAUNCH] Please run bootstrap.py first.", file=sys.stderr)
        return False

    # --- Stage 1: Ensure pip is installed in the portable python ---
    portable_pip_exe = os.path.join(PORTABLE_PYTHON_DIR, "Scripts", "pip.exe")
    if not os.path.exists(portable_pip_exe):
        print("[LAUNCH] Pip not found in portable python. Bootstrapping pip...")
        # Download get-pip.py
        if not os.path.exists(GET_PIP_SCRIPT):
            print(f"[LAUNCH] Downloading {GET_PIP_SCRIPT}...")
            try:
                response = requests.get(GET_PIP_URL)
                response.raise_for_status()
                with open(GET_PIP_SCRIPT, "w") as f:
                    f.write(response.text)
            except requests.exceptions.RequestException as e:
                print(f"[LAUNCH] ERROR: Failed to download get-pip.py: {e}", file=sys.stderr)
                return False
        
        # Run get-pip.py
        try:
            subprocess.run([PORTABLE_PYTHON_EXE, GET_PIP_SCRIPT], check=True)
        except subprocess.CalledProcessError as e:
            print(f"[LAUNCH] ERROR: Failed to run get-pip.py: {e}", file=sys.stderr)
            return False
        print("[LAUNCH] Pip bootstrapped successfully.")

    # --- Stage 2: Ensure virtualenv is installed ---
    portable_virtualenv_exe = os.path.join(PORTABLE_PYTHON_DIR, "Scripts", "virtualenv.exe")
    if not os.path.exists(portable_virtualenv_exe):
        print("[LAUNCH] virtualenv not found. Installing...")
        try:
            subprocess.run([portable_pip_exe, "install", "virtualenv"], check=True)
        except subprocess.CalledProcessError as e:
            print(f"[LAUNCH] ERROR: Failed to install virtualenv: {e}", file=sys.stderr)
            return False
        print("[LAUNCH] virtualenv installed successfully.")

    # --- Stage 3: Create the clean virtual environment ---
    if not os.path.exists(VENV_DIR):
        print(f"[LAUNCH] Creating clean virtual environment in '{VENV_DIR}'...")
        try:
            subprocess.run([portable_virtualenv_exe, VENV_DIR], check=True)
        except subprocess.CalledProcessError as e:
            print(f"[LAUNCH] ERROR: Failed to create virtual environment: {e}", file=sys.stderr)
            return False

    # --- Stage 4: Install dependencies into the new virtual environment ---
    print("[LAUNCH] Installing dependencies...")
    clean_pip_exe = os.path.join(VENV_DIR, "Scripts", "pip.exe")
    try:
        subprocess.run([clean_pip_exe, "install", "-r", "requirements.txt"], check=True)
    except subprocess.CalledProcessError as e:
        print(f"[LAUNCH] ERROR: Failed to install dependencies: {e}", file=sys.stderr)
        return False

    print("[LAUNCH] Environment setup complete.")
    
    # --- Stage 5: Launch the Control Plane ---
    print("\033[95m🚀 Launching Control Plane...\033[0m")
    control_plane_script = os.path.join("core_engine", "control_plane.py")
    clean_python_exe = os.path.join(VENV_DIR, "Scripts", "python.exe")
    try:
        # Using Popen to run in the background and continue
        subprocess.Popen([clean_python_exe, control_plane_script])
        print("\033[92m✅ Control Plane is running in the background.\033[0m")
    except Exception as e:
        print(f"\033[91m❌ ERROR: Failed to launch Control Plane: {e}\033[0m", file=sys.stderr)
        return False
        
    return True

if __name__ == "__main__":
    if not run_launch():
        sys.exit(1)