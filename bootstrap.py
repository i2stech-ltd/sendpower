import os
import requests
import zipfile
import sys
import subprocess

# --- Configuration ---
PYTHON_VERSION = "3.10.11"
PYTHON_DIR = "python-embed"
REQUIREMENTS_FILE = 'requirements.txt'

def run_genesis():
    """
    Ensures a clean, portable Python environment exists, bootstrapping pip if necessary.
    Returns the path to the python executable if successful, otherwise None.
    """
    python_exe_path = os.path.join(PYTHON_DIR, 'python.exe')
    pip_check_path = os.path.join(PYTHON_DIR, 'Scripts', 'pip.exe')

    # --- 1. Check for Existing Clean Environment ---
    if os.path.exists(python_exe_path) and os.path.exists(pip_check_path):
        print(f"\033[92m✅ [GENESIS] Portable Python & pip already exist. Skipping download.\033[0m")
        return python_exe_path

    # --- 2. Download Portable Python ---
    zip_name = f"python-{PYTHON_VERSION}-embed-amd64.zip"
    download_url = f"https://www.python.org/ftp/python/{PYTHON_VERSION}/{zip_name}"
    print(f"\033[94m⇓ [GENESIS] Downloading clean Python {PYTHON_VERSION} environment...\033[0m")
    try:
        response = requests.get(download_url, stream=True)
        response.raise_for_status()
        with open(zip_name, "wb") as f:
            for chunk in response.iter_content(chunk_size=8192):
                f.write(chunk)
    except requests.exceptions.RequestException as e:
        print(f"\033[91m❌ [GENESIS] ERROR: Failed to download Python: {e}\033[0m", file=sys.stderr)
        return None

    # --- 3. Extract and Patch ---
    print(f"\033[94m🔧 [GENESIS] Download complete. Extracting to '{PYTHON_DIR}'...\033[0m")
    try:
        with zipfile.ZipFile(zip_name, "r") as zip_ref:
            zip_ref.extractall(PYTHON_DIR)
    except zipfile.BadZipFile as e:
        print(f"\033[91m❌ [GENESIS] ERROR: Failed to extract Python archive: {e}\033[0m", file=sys.stderr)
        return None
    finally:
        if os.path.exists(zip_name):
            os.remove(zip_name)

    # Find and patch the ._pth file to enable site-packages
    pth_files = [f for f in os.listdir(PYTHON_DIR) if f.endswith("._pth")]
    if pth_files:
        pth_file = os.path.join(PYTHON_DIR, pth_files[0])
        print(f"\033[94m🔧 [GENESIS] Patching '{pth_file}' to enable site-packages...\033[0m")
        with open(pth_file, "r+") as f:
            content = f.read()
            if "import site" not in content:
                f.write("\nimport site\n")

    # --- 4. Bootstrap Pip ---
    get_pip_url = "https://bootstrap.pypa.io/get-pip.py"
    get_pip_path = "get-pip.py"
    print(f"\033[94m⇓ [GENESIS] Bootstrapping pip installer...\033[0m")
    try:
        response = requests.get(get_pip_url)
        response.raise_for_status()
        with open(get_pip_path, "wb") as f:
            f.write(response.content)
        
        subprocess.run([python_exe_path, get_pip_path], check=True, capture_output=True)
        print(f"\033[92m✅ [GENESIS] pip bootstrapped successfully.\033[0m")

    except (requests.exceptions.RequestException, subprocess.CalledProcessError) as e:
        print(f"\033[91m❌ [GENESIS] ERROR: Failed to bootstrap pip: {e}\033[0m", file=sys.stderr)
        if isinstance(e, subprocess.CalledProcessError):
            print(e.stderr.decode(), file=sys.stderr)
        return None
    finally:
        if os.path.exists(get_pip_path):
            os.remove(get_pip_path)

    print(f"\033[92m✅ [GENESIS] Clean environment created successfully.\033[0m")
    return python_exe_path

def install_dependencies(python_exe):
    """Installs all packages from the requirements.txt file."""
    if not os.path.exists(REQUIREMENTS_FILE):
        print(f"\033[93m⚠️ [DEPS] {REQUIREMENTS_FILE} not found. Skipping dependency installation.\033[0m")
        return True

    print(f"\033[94m📦 [DEPS] Installing dependencies from {REQUIREMENTS_FILE}...\033[0m")
    try:
        command = [python_exe, "-m", "pip", "install", "-r", REQUIREMENTS_FILE]
        subprocess.run(command, check=True, capture_output=True)
        print(f"\033[92m✅ [DEPS] All dependencies installed successfully.\033[0m")
        return True
    except subprocess.CalledProcessError as e:
        print(f"\033[91m❌ [DEPS] ERROR: Failed to install dependencies.\033[0m", file=sys.stderr)
        print(e.stderr.decode(), file=sys.stderr)
        return False

if __name__ == "__main__":
    print("\033[95m--- Starting Environment Bootstrap ---\033[0m")
    python_executable = run_genesis()
    if not python_executable:
        print("\033[91m❌ Bootstrap failed: Could not create Python environment.\033[0m", file=sys.stderr)
        sys.exit(1)
    
    if not install_dependencies(python_executable):
        print("\033[91m❌ Bootstrap failed: Could not install dependencies.\033[0m", file=sys.stderr)
        sys.exit(1)

    print("\033[92m🎉 --- Bootstrap Complete! Environment is ready. ---\033[0m")