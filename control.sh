#!/bin/bash
# control node: Ansible and boto3 (aws_ec2 dynamic inventory) in ONE Python environment.
# Log: /var/log/cloud-init-output.log   Done marker: /var/log/control-setup.done

dnf install -y git python3.11 python3.11-pip

# Current ansible-core needs Python 3.11+, the system python3 on RHEL 9 is 3.9.
python3.11 -m venv /opt/ansible
/opt/ansible/bin/pip install --upgrade pip
/opt/ansible/bin/pip install boto3 botocore

# Put ansible, ansible-playbook, ansible-vault ... on the PATH for every user
for bin in /opt/ansible/bin/ansible*; do
  ln -sf "$bin" /usr/local/bin/
done

/usr/local/bin/ansible --version > /var/log/control-setup.done
