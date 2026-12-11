# How to Use These Data Templates

This directory contains example files for the data the sending engine uses. To get started, you must copy these templates and fill them with your own data.

1.  **Recipients**: Copy `recipients.example.csv` to a new file named `recipients.csv`. Edit `recipients.csv` to include your actual recipient list. You can add as many columns as you like for personalization.

2.  **Subjects**: Copy `subjects.example.txt` to a new file named `subjects.txt`. Edit `subjects.txt` and add all the subject lines you want the engine to choose from randomly.

3.  **Senders**: Copy `senders.example.txt` to a new file named `senders.txt`. Edit `senders.txt` and add the sender names you want the engine to use.

**Important**: The `.gitignore` file is configured to prevent your actual data files (`recipients.csv`, `subjects.txt`, `senders.txt`) from ever being uploaded to your GitHub repository. Only the template files will be stored.