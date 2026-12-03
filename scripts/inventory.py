#!/usr/bin/env python3
"""Create Ansible inventory from actual Terraform outputs."""
import json
import os
import pathlib
import subprocess

root = pathlib.Path(__file__).resolve().parents[1]
machines = json.loads(subprocess.check_output(
    ["terraform", "-chdir=" + str(root / "terraform"), "output", "-json", "machines"],
    text=True,
))
key = str(pathlib.Path(
    os.environ.get("DIPLOMA_SSH_KEY_PATH", "~/.ssh/netology-diplom")
).expanduser())
bastion = machines["bastion"]["public_ip"]
if not bastion:
    raise SystemExit("Bastion public IP is not available")

inv = {"all": {"vars": {
    "ansible_user": "ubuntu",
    "ansible_ssh_private_key_file": key,
    "ansible_python_interpreter": "/usr/bin/python3"
}, "children": {}}}
for name, vm in machines.items():
    host = {"ansible_host": vm["private_ip"], "private_ip": vm["private_ip"]}
    if vm["role"] == "bastion":
        host["ansible_host"] = bastion
        host["ansible_ssh_common_args"] = "-o StrictHostKeyChecking=accept-new -o IdentitiesOnly=yes"
    else:
        host["ansible_ssh_common_args"] = (
            "-o StrictHostKeyChecking=accept-new -o IdentitiesOnly=yes "
            f"-o ProxyCommand='ssh -i {key} -o StrictHostKeyChecking=accept-new "
            f"-o IdentitiesOnly=yes -W %h:%p ubuntu@{bastion}'"
        )
    role = inv["all"]["children"].setdefault(vm["role"], {"hosts": {}})
    alias = name if vm["role"] == "web" else name + "-vm"
    role["hosts"][alias] = host

path = root / "ansible" / "inventory.yml"
path.write_text(json.dumps(inv, indent=2) + "\n", encoding="utf-8")
path.chmod(0o600)
print(f"Generated {path}")
