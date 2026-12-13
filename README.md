# Connect to Private EC2 with AWS Systems Manager

A private **Ubuntu** and a private **Windows** EC2 instance with no public
IPs, no SSH keys, no key pair and **no inbound rules at all**, managed
entirely through **AWS Systems Manager**. **Session Manager** gives you Bash
and PowerShell, **port forwarding** brings each instance's web page to your
laptop, **Fleet Manager** opens the Windows desktop in the browser with 3389
closed, and every session is streamed to **CloudWatch Logs**, the audit trail
SSH and RDP don't give you.

| Piece | Where | Role |
|---|---|---|
| **ssm-vpc** | `10.0.0.0/24`, us-east-2 | public NAT subnet `10.0.0.0/26`, private subnets `10.0.0.128/26` and `10.0.0.192/26`; internet gateway and `ssm-nat-gateway` |
| **ubuntu-instance-*suffix*** | private subnet 1 | Ubuntu 26.04, `t3.micro`, no public IP, no user data |
| **windows-instance-*suffix*** | private subnet 2 | Windows Server 2025, `t3.medium`, no public IP; boot script creates `rdpadmin` |
| **ssm-security-group** | both instances | **zero inbound rules**, all outbound |
| **EC2SSMRole-*suffix*** / **EC2SSMProfile-*suffix*** | IAM | `AmazonSSMManagedInstanceCore`, write to the session log group, read the RDP secret |
| **InstallApacheOnUbuntu-*suffix***, **InstallIIS-*suffix*** | SSM documents | `Command` documents that install a web server and a page naming its server |
| **SSM-SessionManagerRunShell** | SSM document | Session Manager preferences: stream every session to the log group |
| **/aws/ssm/sessions-*suffix*** | CloudWatch Logs | session transcripts from both instances, kept 7 days |
| **ssm-rdpadmin-*suffix*** | Secrets Manager | random password for `rdpadmin`, deleted immediately on destroy |

Every build picks a random six-character hex *suffix* (for example `3f9a1c`)
so several copies of the lab can share one account. The scripts target this
build's instances by ID, never by name. Run `terraform -chdir=01-ssm output`
to see the suffix, instance IDs and names.

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="architecture-dark.svg">
  <img alt="An admin uses Systems Manager from the AWS console or the CLI with the session-manager-plugin for shell sessions, port forwarding and Fleet Manager Remote Desktop. A Ubuntu 26.04 t3.micro instance running Apache and a Windows Server 2025 t3.medium instance running IIS sit in private subnets with no public IPs and a security group with zero inbound rules; both carry the suffixed EC2SSMProfile instance profile, and their SSM agents connect out over HTTPS through the ssm-nat-gateway. Run Command installs the web servers from the InstallApacheOnUbuntu and InstallIIS documents. Session transcripts from both instances stream to the /aws/ssm/sessions log group in CloudWatch Logs, and the Windows instance reads the rdpadmin password from Secrets Manager at boot." src="architecture-light.svg">
</picture>

Regenerate with `python3 -B make_diagram.py`.

The SSM agent on each instance makes outbound HTTPS calls to Systems Manager
through the NAT gateway. Shells, port forwards and Remote Desktop all travel
back down that outbound channel, so nothing ever connects in: no bastion, no
port 22, no port 3389, no port 80.

**`01-ssm/`** is the whole stack: `networking.tf`, `security_groups.tf`,
`roles.tf`, `ubuntu_server.tf`, `windows_server.tf`, the Run Command
documents in `ssm.tf`, session logging in `logging.tf` and the RDP secret in
`secrets.tf`.

### Session Manager preferences

Session Manager reads its preferences (logging, idle timeout, shell profile)
from one fixed-name document per account and region,
`SSM-SessionManagerRunShell`. The console's **Preferences** page creates it
the first time anyone saves there, so it may already exist.

`apply.sh` checks before applying:

* **It doesn't exist:** the lab creates it, pointing at
  `/aws/ssm/sessions-<suffix>` with CloudWatch streaming on, and `destroy.sh`
  removes it again.
* **It already exists and the lab didn't create it:** the lab leaves it
  untouched and prints a `WARNING`. Sessions are then logged wherever those
  preferences say (`validate.sh` prints the group, or a warning if CloudWatch
  logging is off). To use the lab's group, set it on the **Preferences** tab
  of **Systems Manager > Session Manager** or delete the document before applying.

The lab never takes over or deletes preferences it didn't create.

## Prerequisites

* [An AWS Account](https://aws.amazon.com/console/)
* [Install AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
* [Install the Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
  (`check_env.sh` requires it; CLI sessions and port forwarding need it)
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

`apply.sh` applies `01-ssm`, waits until both instances are **Online** in
Systems Manager, runs both Run Command documents and prints their status,
then runs `validate.sh`. Re-running it is safe. `validate.sh` prints:

```
NOTE: Instance i-0123456789abcdef0 has no public IP.
NOTE: Instance i-0fedcba9876543210 has no public IP.
NOTE: Security group sg-0abc1234def567890 has 0 inbound rules.
NOTE: Ubuntu shell:     aws ssm start-session --target i-0123456789abcdef0 --region us-east-2
NOTE: Windows shell:    aws ssm start-session --target i-0fedcba9876543210 --region us-east-2
NOTE: Port forward:     aws ssm start-session --target i-0123456789abcdef0 \
NOTE:                     --region us-east-2 \
NOTE:                     --document-name AWS-StartPortForwardingSession \
NOTE:                     --parameters '{"portNumber":["80"],"localPortNumber":["8080"]}'
NOTE:   then open       http://localhost:8080
NOTE: Port forward:     aws ssm start-session --target i-0fedcba9876543210 \
NOTE:                     --region us-east-2 \
NOTE:                     --document-name AWS-StartPortForwardingSession \
NOTE:                     --parameters '{"portNumber":["80"],"localPortNumber":["8081"]}'
NOTE:   then open       http://localhost:8081
NOTE: Session log group: /aws/ssm/sessions-3f9a1c
NOTE: Remote Desktop:   Systems Manager > Fleet Manager > windows-instance-3f9a1c >
NOTE:                   Node actions > Connect > Connect with Remote Desktop
NOTE: RDP user:         rdpadmin
NOTE: RDP secret:       ssm-rdpadmin-3f9a1c
NOTE: RDP password:     <random>
```

## Try it

1. **No way in.** In the EC2 console, neither instance has a public IP, and
   `ssm-security-group` has no inbound rules.
2. **Shell session.** Run the `Ubuntu shell` or `Windows shell` command from
   `validate.sh`, or in the console open **Systems Manager > Fleet Manager**,
   select the instance, then **Node actions > Connect > Start terminal
   session**. You get Bash on Ubuntu and PowerShell on Windows.
3. **Port forwarding.** Run one `Port forward` command per terminal and open
   `http://localhost:8080` (*Hello from ubuntu-instance-suffix via SSM*) and
   `http://localhost:8081` (*Hello from windows-instance-suffix via SSM*).
   Port 80 is reached through the agent, not the network.
4. **Remote Desktop in the browser.** Open **Systems Manager > Fleet
   Manager**, select `windows-instance-<suffix>`, then **Node actions >
   Connect > Connect with Remote Desktop**. Choose **User credentials**
   and sign in as `rdpadmin` with the password `validate.sh` printed (also
   in the `ssm-rdpadmin-<suffix>` secret). Port 3389 stays closed.
5. **Session logs.** Run a few commands in a shell session, then open
   **CloudWatch > Log groups > /aws/ssm/sessions-<suffix>**. Each session is
   a log stream named after the session ID, and lines appear while the
   session is still open.
6. **Run Command again.** Re-run a document against its instance:

   ```bash
   aws ssm send-command --region us-east-2 \
     --document-name "$(terraform -chdir=01-ssm output -raw apache_document_name)" \
     --instance-ids "$(terraform -chdir=01-ssm output -raw ubuntu_instance_id)"
   ```

## Run Command documents

Both are defined in `01-ssm/ssm.tf`, and every step is safe to repeat.

### InstallApacheOnUbuntu-*suffix*

```json
{
  "schemaVersion": "2.2",
  "description": "Install Apache2 and a hello page on Ubuntu",
  "mainSteps": [{
    "action": "aws:runShellScript",
    "name": "installApache",
    "inputs": {
      "runCommand": [
        "export DEBIAN_FRONTEND=noninteractive",
        "apt-get update -q",
        "apt-get install -y -q apache2",
        "systemctl enable --now apache2",
        "echo 'Hello from ubuntu-instance-<suffix> via SSM' > /var/www/html/index.html",
        "echo 'Apache is serving on port 80'"
      ]
    }
  }]
}
```

### InstallIIS-*suffix*

```json
{
  "schemaVersion": "2.2",
  "description": "Install IIS and a hello page on Windows",
  "mainSteps": [{
    "action": "aws:runPowerShellScript",
    "name": "installIIS",
    "inputs": {
      "runCommand": [
        "Install-WindowsFeature -Name Web-Server | Out-Null",
        "Start-Service W3SVC",
        "Set-Content -Path C:\\inetpub\\wwwroot\\index.html -Value 'Hello from windows-instance-<suffix> via SSM' -Encoding ASCII",
        "Write-Output 'IIS is serving on port 80'"
      ]
    }
  }]
}
```

## Teardown

```bash
./destroy.sh
```

This removes the instances, NAT gateway, Elastic IP, VPC, IAM role, both Run
Command documents, the log group and the secret (no recovery window). It
removes `SSM-SessionManagerRunShell` only if this lab created it.
