
# engine/branding.py

ASCII_ART = r"""
███████╗███████╗███╗   ██╗██████╗ ██████╗  ██████╗ ██╗    ██╗███████╗██████╗ 
██╔════╝██╔════╝████╗  ██║██╔══██╗██╔══██╗██╔═══██╗██║    ██║██╔════╝██╔══██╗
███████╗█████╗  ██╔██╗ ██║██║  ██║██████╔╝██║   ██║██║ █╗ ██║█████╗  ██████╔╝
╚════██║██╔══╝  ██║╚██╗██║██║  ██║██╔══██╗██║   ██║██║███╗██║██╔══╝  ██╔══██╗
███████║███████╗██║ ╚████║██████╔╝██║  ██║╚██████╔╝╚███╔███╔╝███████╗██║  ██║
╚══════╝╚══════╝╚═╝  ╚═══╝╚═════╝ ╚═╝  ╚═╝ ╚═════╝  ╚══╝╚══╝ ╚══════╝╚═╝  ╚═╝
"""

TAGLINE = "The Adaptive Deliverability Engine: The Unfair Advantage for Your Inbox"
CREDITS = "A project by @i2sltd.tech & Mriridescent.africa"

def display_brand():
    """Prints the full brand block to the console."""
    print(ASCII_ART)
    print(f"\n{TAGLINE}")
    print(f"{CREDITS}\n")

if __name__ == "__main__":
    display_brand()