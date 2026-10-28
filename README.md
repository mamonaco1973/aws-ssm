# Managing Private EC2 Instances with AWS Systems Manager

A private **Ubuntu** and a private **Windows** EC2 instance with no public
IPs, no SSH keys and no open inbound ports, managed entirely through **AWS
Systems Manager**. **Session Manager** gives you a shell or PowerShell in the
browser or from the CLI, and two custom **SSM Command documents** install a
web server on each instance with **Run Command**.

| Piece | Where | Role |
|---|---|---|
| **ssm-vpc** | `10.0.0.0/24`, us-east-2 | a public NAT subnet `10.0.0.0/26` and private subnets `10.0.0.128/26` and `10.0.0.192/26`; internet gateway and `ssm-nat-gateway` |
| **ubuntu-instance** | private subnet 1 | Ubuntu 24.04, `t2.micro`, no public IP |
| **windows-instance** | private subnet 2 | Windows Server 2022, `t2.medium`, no public IP |
| **EC2SSMRole** / **EC2SSMProfile** | IAM | `AmazonSSMManagedInstanceCore` on both instances |
| **ssm-security-group** | both instances | allows 443 in, all out |
| **ssm-http-security-group** | both instances | allows 80 from inside the VPC |
| **InstallApacheOnUbuntu**, **InstallIIS** | SSM documents | `Command` documents that install a web server and a hello page |

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="architecture-dark.svg">
  <img alt="An admin opens sessions through Systems Manager from the AWS console or CLI. A Ubuntu 24.04 t2.micro instance and a Windows Server 2022 t2.medium instance sit in private subnets of ssm-vpc with no public IPs; both carry the EC2SSMProfile instance profile with AmazonSSMManagedInstanceCore, and their SSM agents connect out over HTTPS through the ssm-nat-gateway. Two custom Command documents, InstallApacheOnUbuntu and InstallIIS, can be run on them with Run Command." src="architecture-light.svg">
</picture>

Regenerate with `python3 make_diagram.py`.

**`01-ssm/`** is the whole stack: `networking.tf`, `security_groups.tf`,
`roles.tf`, `ubuntu_server.tf`, `windows_server.tf` and the two documents in
`ssm.tf`.

The SSM agent on each instance makes outbound HTTPS calls to Systems Manager
through the NAT gateway; nothing connects in to the instances, so there's no
bastion and no port 22 or 3389 to protect.

## Prerequisites

* [An AWS Account](https://aws.amazon.com/console/)
* [Install AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
  and the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
  for CLI sessions
* [Install Terraform](https://developer.hashicorp.com/terraform/install)
* [Install jq](https://jqlang.github.io/jq/download/)

If this is your first time watching our content, we recommend starting with
this video: [AWS + Terraform: Easy Setup](https://youtu.be/BCMQo0CB9wk).

## Deploy

```bash
git clone https://github.com/mamonaco1973/aws-ssm.git
cd aws-ssm
./apply.sh
```

`apply.sh` applies `01-ssm` and runs `validate.sh`, which prints each
instance's private IP and the command to connect:

```
NOTE: Private IP address for Windows server is '10.0.0.200'
NOTE: CLI to connect to windows - 'aws ssm start-session --target i-0123456789abcdef0 --region us-east-2'
NOTE: Private IP address for Ubuntu server is '10.0.0.140'
NOTE: CLI to connect to ubuntu - 'aws ssm start-session --target i-0fedcba9876543210 --region us-east-2'
```

## Try it

1. In the EC2 console, confirm neither instance has a public IP.
2. Open a session: in **Systems Manager > Session Manager > Start
   session**, or with the `aws ssm start-session` commands above. You get
   Bash on Ubuntu and PowerShell on Windows.
3. Run a document. In **Systems Manager > Run Command**, choose
   `InstallApacheOnUbuntu` or `InstallIIS` and target the instance, or:

   ```bash
   aws ssm send-command --document-name InstallApacheOnUbuntu \
     --targets Key=tag:Name,Values=ubuntu-instance --region us-east-2
   ```

   Terraform only creates the documents; nothing runs them for you.
4. From a session on the other instance, `curl` the web server's private IP
   to see the hello page.

## SSM documents

### InstallApacheOnUbuntu

This document installs Apache on the Ubuntu instance and deploys a simple web page.

```json
{
  "schemaVersion": "2.2",
  "description": "Install Apache and Hello World page on Ubuntu",
  "mainSteps": [{
    "action": "aws:runShellScript",
    "name": "installApache",
    "inputs": {
      "runCommand": [
        "sudo apt update",
        "sudo apt install -y apache2",
        "echo 'Hello from Ubuntu via SSM!' | sudo tee /var/www/html/index.html",
        "sudo systemctl enable apache2",
        "sudo systemctl start apache2"
      ]
    }
  }]
}
```

### InstallIIS

This document installs IIS on the Windows instance and configures a basic site.

```json
{
  "schemaVersion": "2.2",
  "description": "Install IIS and Hello World page on Windows",
  "mainSteps": [{
    "action": "aws:runPowerShellScript",
    "name": "installIIS",
    "inputs": {
      "runCommand": [
        "Install-WindowsFeature -Name Web-Server",
        "Add-Content -Path 'C:\\inetpub\\wwwroot\\index.html' -Value 'Hello from Windows via SSM!'"
      ]
    }
  }]
}
```

These documents are registered using Terraform and then invoked programmatically or via CLI:

```bash
aws ssm send-command   --document-name "InstallApacheOnUbuntu"   --targets "Key=tag:Name,Values=ubuntu-instance"   --comment "Install Apache via SSM"
```

```bash
aws ssm send-command   --document-name "InstallIISHelloWorld"   --targets "Key=tag:Name,Values=windows-instance"   --comment "Install IIS via SSM"
```

This allows hands-off configuration of instances **immediately after launch**, making the instances production-ready without manual intervention.

## Teardown

```bash
./destroy.sh
```
