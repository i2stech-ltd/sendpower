import sys
try:
    import ctypes
except ImportError:
    with open("CORRUPT", "w") as f:
        f.write("1")
    sys.exit(1)
sys.exit(0)