#!/bin/bash
# This script automatically installs all Python dependencies for the project.

echo "Installing project dependencies..."

# Ensure pip is up-to-date
python3 -m pip install --upgrade pip

# Install all required packages
python3 -m pip install -r requirements.txt

echo "Installation complete."