#!/usr/bin/env python3
"""Compatibility wrapper (spec name). DKIM generation happens in deploy.sh.
This script prints the DKIM TXT value for the configured sending domain.
"""
from common import load_env, sending_domain
from cf_provisioner import read_dkim_value

if __name__ == "__main__":
    env = load_env()
    print(read_dkim_value(sending_domain(env)))
