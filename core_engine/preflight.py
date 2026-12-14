
import sys
import subprocess

def get_spam_score(file_path):
    """
    Passes an email file to spamc and returns the spam score.
    """
    try:
        with open(file_path, 'rb') as f:
            email_content = f.read()
        
        result = subprocess.run(['spamc', '-R'], input=email_content, capture_output=True, text=True)
        
        if result.returncode == 0:
            # Example output: "1.5/5.0"
            score_line = result.stdout.strip()
            score = score_line.split('/')[0].strip()
            return float(score)
        else:
            # Return a high score on error to be safe
            return 99.9
            
    except (IOError, FileNotFoundError):
        # If the file doesn't exist, it can't be sent.
        return 99.9
    except Exception:
        # Catch any other parsing or subprocess errors.
        return 99.9

if __name__ == "__main__":
    if len(sys.argv) > 1:
        email_file = sys.argv[1]
        score = get_spam_score(email_file)
        print(score)
    else:
        # No file passed, return a high score.
        print(99.9)