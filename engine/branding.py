
# engine/branding.py

import re
from bs4 import BeautifulSoup
import base64

ASCII_ART = r"""..."""  # ASCII art remains the same

TAGLINE = "The Adaptive Deliverability Engine: The Unfair Advantage for Your Inbox"
CREDITS = "A project by @i2sltd.tech & Mriridescent.africa"

def display_brand():
    """Prints the full brand block to the console."""
    print(ASCII_ART)
    print(f"\n{TAGLINE}")
    print(f"{CREDITS}\n")

def apply_branding(html_content, config, send_id, recipient_id):
    """Applies branding, tracking, and other modifications to the email body."""
    soup = BeautifulSoup(html_content, 'html.parser')

    # --- Link Branding and Tracking ---
    if config.get('ENABLE_TRACKING', 'false').lower() == 'true':
        tracking_domain = f"https://{config.get('TRACKING_SUBDOMAIN')}.{config.get('ROOT_DOMAIN')}"
        tracking_id = f"{send_id}.{recipient_id}"

        # Replace all links
        for a in soup.find_all('a', href=True):
            original_url = a['href']
            # Don't rewrite unsubscribe links or mailto links
            if 'unsubscribe' in original_url.lower() or original_url.startswith('mailto:'):
                continue
            
            encoded_url = base64.urlsafe_b64encode(original_url.encode()).decode()
            a['href'] = f"{tracking_domain}/track/click/{tracking_id}?url={encoded_url}"

        # Add tracking pixel
        tracking_pixel_url = f"{tracking_domain}/track/open/{tracking_id}"
        pixel_tag = soup.new_tag('img', src=tracking_pixel_url, width='1', height='1', alt='')
        soup.body.append(pixel_tag)

    # --- Unsubscribe Link ---
    # (Future unsubscribe logic will go here)

    return str(soup)

if __name__ == "__main__":
    display_brand()