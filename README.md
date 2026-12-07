# Todo App on AWS with Terraform and Ansible

A full-stack Todo application deployed to AWS EC2. Terraform provisions the infrastructure, and Ansible configures Docker and deploys PostgreSQL, the Node.js API, and the React client to separate instances.

## Architecture

```text
Browser ── HTTP :80 ──> React client (EC2, Docker :3000)
Browser ── HTTP :5000 ─> Node.js / Express API (EC2, Docker :5000)
                                │
                                └── PostgreSQL (EC2, Docker :5432)

Ansible control node ── SSH ──> Database, API, and frontend EC2 instances
```

![Screenshot of the deployed Todo application](outcome_ansible_todo.png)

The React app provides a Todo list with create, list, edit, and delete operations. The Express API exposes the `/todos` endpoints, and PostgreSQL stores the Todo records.

## Technology stack

- **Infrastructure:** Terraform, AWS EC2, default VPC, security group
- **Configuration and deployment:** Ansible, dynamic AWS EC2 inventory
- **Containers:** Docker
- **Application:** React, Node.js, Express, PostgreSQL

## Repository layout

```text
.
├── client/                 # React application and Dockerfile
├── database/               # PostgreSQL initialization SQL and Dockerfile
├── server/                 # Express API and Dockerfile
├── terraform_infra/        # AWS infrastructure definitions and outputs
├── ansible.cfg             # Ansible defaults
├── inventory_aws_ec2.yml   # Dynamic inventory configuration
├── docker_postgre.yml      # PostgreSQL deployment playbook
├── docker_nodejs.yml       # API deployment playbook
└── docker_react.yml        # React deployment playbook
```

## Deployment

### Prerequisites

- An AWS account and AWS credentials with permission to manage the required EC2 and networking resources
- Terraform and Ansible installed on the machine used to manage the deployment
- An AWS EC2 key pair and its private key
- Python packages `boto3` and `botocore` in Ansible's Python environment 

Review `terraform_infra/variable.tf` and `terraform_infra/main.tf` before applying. Set the key pair name and make sure the private-key and application source paths used by the Terraform provisioners match your local setup. The current configuration expects the `halit-key` key pair by default and refers to a sibling `todo-app-pern` source directory in a provisioner.

From the repository root:

```sh
cd terraform_infra
terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

The Terraform configuration creates four EC2 instances: one Ansible control node and separate database, API, and frontend nodes. The default region is `us-east-1`. Terraform outputs the control node connection details and the public IP addresses of the instances.

### 2. Configure Ansible and application settings

Run Ansible from the repository root, where `ansible.cfg` and `inventory_aws_ec2.yml` are located. The dynamic inventory selects running instances tagged `stack=ansible_project` in `us-east-1`; Ansible connects to their private IP addresses. Run it from the control node or another machine that can reach those private addresses and has AWS credentials or an attached IAM role with permission to describe EC2 instances.

Check that the inventory can find the instances:

```sh
ansible-inventory --graph
ansible all -m ansible.builtin.ping
```

Before deploying, create these environment files in the relevant build contexts. Replace the placeholders with values for your deployment; do not commit real credentials.

`server/.env`:

```dotenv
SERVER_PORT=5000
DB_USER=postgres
DB_PASSWORD=replace-with-a-strong-password
DB_NAME=clarustodo
DB_HOST=<database-private-ip>
DB_PORT=5432
```

`client/.env`:

```dotenv
REACT_APP_BASE_URL=http://<api-public-ip>:5000/
```

Keep the trailing slash in `REACT_APP_BASE_URL`: the client appends `todos` to this base URL. Use the same password for `DB_PASSWORD` and the Ansible Vault `db_password` value.

The React URL must be reachable from the user's browser. The current Ansible playbooks copy and build the application directories but do not generate these `.env` files.

Create the encrypted database password file used by the PostgreSQL playbook:

```sh
ansible-vault create secret.yml
```

Add a `db_password` value that matches `DB_PASSWORD` in `server/.env`. The repository `.gitignore` excludes `secret.yml`, environment files, private keys, and Terraform state; keep them out of source control.

### 3. Deploy the application

Run the playbooks from the repository root, in dependency order:

```sh
ansible-playbook docker_postgre.yml --ask-vault-pass
ansible-playbook docker_nodejs.yml
ansible-playbook docker_react.yml
```

The playbooks install and enable Docker on their target instances, build images from the local application directories, and start containers with a restart policy. PostgreSQL data is persisted on the database instance at `/db-data`.

Once deployed, open `http://<frontend-public-ip>/` in a browser. The API's Todo endpoint is available at `http://<api-public-ip>:5000/todos`.

## Important security notes

- The Terraform security group currently allows inbound SSH (`22`), HTTP (`80`), PostgreSQL (`5432`), and API (`5000`) traffic from `0.0.0.0/0`. Restrict these rules to trusted IP ranges and required sources before using this setup beyond a temporary learning environment. In particular, PostgreSQL should not be publicly accessible.
- Never commit plaintext passwords, `.env` files, private keys, or Terraform state. Ansible Vault encrypts `secret.yml`, but the Vault password must be stored separately and must never be committed.
- This repository is a learning project, not a production-hardened deployment. Review network access, secret handling, application configuration, and container runtime choices before adapting it for production.

## Cleanup

When the environment is no longer needed, remove the AWS resources from the Terraform directory:

```sh
cd terraform_infra
terraform destroy
```
