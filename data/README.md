# How to Use These Data Templates

This directory contains example files for the data the sending engine uses. To get started, you must copy these templates and fill them with your own data.

**The engine will prioritize `recipients.csv` if it exists. If not, it will look for `recipients.txt`.**

1.  **For Personalized Emails (CSV)**: Copy `recipients.example.csv` to a new file named `recipients.csv`. Edit `recipients.csv` to include your actual recipient list. You can add as many columns as you like for personalization.

2.  **For Simple Lists (TXT)**: If you don't need personalization, copy `recipients.example.txt` to a new file named `recipients.txt`. Edit `recipients.txt` and add one email address per line.

3.  **Subjects**: Copy `subjects.example.txt` to a new file named `subjects.txt`. Edit `subjects.txt` and add all the subject lines you want the engine to choose from randomly.

4.  **Senders**: Copy `senders.example.txt` to a new file named `senders.txt`. Edit `senders.txt` and add the sender names you want the engine to use.

**Important**: The `.gitignore` file is configured to prevent your actual data files (`recipients.csv`, `recipients.txt`, `subjects.txt`, `senders.txt`) from ever being uploaded to your GitHub repository. Only the template files will be stored.