#!/usr/bin/env python3
"""Generate random credentials once, never overwrite a configured deployment."""
import json
import os
import pathlib
import secrets

path = pathlib.Path(__file__).resolve().parents[1] / "ansible" / "secrets.yml"
keys = [
    "elastic_password", "kibana_system_password", "filebeat_password",
    "kibana_reviewer_password", "grafana_admin_password", "grafana_reviewer_password",
    "kibana_encryption_key", "kibana_saved_objects_key", "kibana_reporting_key"
]
if path.exists():
    print("Existing credentials retained.")
else:
    fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump({"secrets": {k: secrets.token_hex(24) for k in keys}}, f, indent=2)
        f.write("\n")
    print("Credentials generated. Never commit secrets.yml.")
