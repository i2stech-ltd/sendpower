#!/usr/bin/env python3
"""The Adaptive Deliverability Engine.

This engine provides a suite of tools for obfuscating email content to bypass
spam filters and other content analysis tools.
"""

import random
import re
import time
import base64
from bs4 import BeautifulSoup

class ObfuscationEngine:
    """The core of the Adaptive Deliverability Engine."""

    def __init__(self, enabled: bool = False):
        """Initialize the engine."""
        self.enabled = enabled

    def spin(self, text: str) -> str:
        """Spin the text to create unique variations."""
        if not self.enabled:
            return text

        # Simple synonym replacement for now
        synonyms = {
            "amazing": ["incredible", "fantastic", "awesome"],
            "great": ["excellent", "wonderful", "superb"],
            "offer": ["deal", "promotion", "special"],
        }

        def replace(match):
            word = match.group(0)
            if word.lower() in synonyms:
                return random.choice(synonyms[word.lower()])
            return word

        return re.sub(r"\b\w+\b", replace, text, flags=re.IGNORECASE)

    def cloak_links(self, html: str, tracking_domain: str) -> str:
        """Cloak all links in the HTML."""
        if not self.enabled:
            return html

        soup = BeautifulSoup(html, "html.parser")
        for a in soup.find_all("a"):
            if "href" in a.attrs:
                original_url = a["href"]
                # This is a simplified example. A real implementation would
                # involve a database to store and retrieve the original URL.
                tracking_id = random.randint(1000, 9999)
                a["href"] = f"https://{tracking_domain}/track/{tracking_id}"
        return str(soup)

    def randomize_html(self, html: str) -> str:
        """Randomize the HTML structure."""
        if not self.enabled:
            return html

        soup = BeautifulSoup(html, "html.parser")
        for tag in soup.find_all():
            # Add a random class name
            random_class = f"c{random.randint(1000, 9999)}"
            if "class" in tag.attrs:
                tag["class"].append(random_class)
            else:
                tag["class"] = [random_class]

            # Add a random invisible element
            if random.random() < 0.1:
                random_span = soup.new_tag("span", style="display:none;")
                random_span.string = f"s{random.randint(1000, 9999)}"
                tag.append(random_span)

        return str(soup)

    def forge_message_id(self, domain: str) -> str:
        """Forge a human-like Message-ID."""
        if not self.enabled:
            return None
        return f"<{time.time()}.{random.randint(1000,9999)}@m1.{domain}>"

    def forge_headers(self, subject: str) -> dict:
        """Generate a set of forged headers."""
        if not self.enabled:
            return {}

        mailers = ["Microsoft Outlook 16.0", "Apple Mail (2.3608.800.8)", "Thunderbird 91.8.0"]
        thread_index = base64.b64encode(random.randbytes(22)).decode("utf-8")

        return {
            "X-Mailer": random.choice(mailers),
            "Thread-Topic": subject,
            "Thread-Index": thread_index,
            "Accept-Language": "en-US",
            "Content-Language": "en-US",
        }