# Project 2: Highly Available Web Tier with ALB and Auto Scaling

A load-balanced, self-healing web tier on AWS. An Application Load Balancer spreads traffic across EC2 instances in two Availability Zones, and an Auto Scaling Group keeps the right number of healthy instances running.

## Goal

- Serve a web application from more than one Availability Zone so one failure does not cause downtime.
- Replace failed instances automatically.
- Add or remove instances based on CPU load.

## Architecture

```mermaid
flowchart TD
    U[Internet users] --> ALB[Application Load Balancer<br/>public subnets, 2 AZs]
    ALB --> TG[Target Group<br/>HTTP:80, health check /]
    TG --> EC2A[EC2 web server<br/>AZ-a]
    TG --> EC2B[EC2 web server<br/>AZ-b]
    ASG[Auto Scaling Group<br/>min 2, desired 2, max 4] -.manages.-> EC2A
    ASG -.manages.-> EC2B
    CW[CloudWatch CPU metric] -.scaling policy.-> ASG
```

## AWS services used

| Service | Purpose |
|---|---|
| EC2 | Apache web servers |
| Launch Template | Defines AMI, instance type, security group and user data |
| Application Load Balancer | Distributes HTTP traffic, runs health checks |
| Target Group | Registers instances and checks their health |
| Auto Scaling Group | Keeps capacity, replaces unhealthy instances, scales on CPU |
| Security Groups | Controls traffic between internet, ALB and instances |
| CloudWatch | CPU metric that drives scaling |

## Configuration

> Replace any value below that differs from what you actually built.

| Setting | Value |
|---|---|
| Region | ap-south-1 (Mumbai) |
| VPC | Default VPC |
| Subnets | 2 public subnets in different AZs |
| AMI | Amazon Linux 2023 |
| Instance type | t3.micro (free-tier eligible) |
| ALB scheme | Internet-facing, listener HTTP:80 |
| Target group | HTTP:80, health check path `/`, healthy threshold 2, interval 30s |
| ASG capacity | Min 2, Desired 2, Max 4 |
| Scaling policy | Target tracking, average CPU 50% |
| Health check type | ELB (so the ASG replaces instances the ALB marks unhealthy) |

### Security groups

| Group | Inbound rule | Reason |
|---|---|---|
| `alb-sg` | HTTP 80 from `0.0.0.0/0` | Public entry point |
| `web-sg` | HTTP 80 from `alb-sg` only | Instances are reachable only through the ALB |

## Steps

1. **Create security groups.** `alb-sg` allows HTTP from anywhere. `web-sg` allows HTTP only from `alb-sg`.
2. **Create a Launch Template.** Amazon Linux 2023, t3.micro, `web-sg`, and the script in [`user-data.sh`](user-data.sh) as user data.
3. **Create a Target Group.** Type Instances, HTTP:80, health check path `/`.
4. **Create the Application Load Balancer.** Internet-facing, select two subnets in different AZs, attach `alb-sg`, and forward HTTP:80 to the target group.
5. **Create the Auto Scaling Group.** Use the launch template, select the same two subnets, attach the target group, enable ELB health checks, set min 2 / desired 2 / max 4.
6. **Add a scaling policy.** Target tracking on average CPU utilization at 50%.

## Testing

| Test | How | Expected result |
|---|---|---|
| Load balancing | Open the ALB DNS name and refresh repeatedly | Instance ID and AZ change between requests |
| Self-healing | Terminate one instance in the EC2 console | ASG launches a replacement and the site stays up |
| Health checks | Stop Apache on one instance (`sudo systemctl stop httpd`) | ALB marks it unhealthy and ASG replaces it |
| Scale out | Run `sudo dnf install -y stress-ng` then `stress-ng --cpu 2 --timeout 300s` on an instance | CPU rises, ASG adds instances (up to 4) |
| Scale in | Stop the load and wait | ASG removes extra instances after the cooldown |

## Common issues and fixes

Keep only the ones you actually ran into, and add your own.

- **Targets show Unhealthy.** The instance security group did not allow port 80 from `alb-sg`, or Apache had not started. Fix the inbound rule and check `systemctl status httpd`.
- **ALB DNS name times out.** The ALB was not in public subnets, or `alb-sg` did not allow port 80.
- **Replacement instances never register.** The ASG was not attached to the target group, or the health check grace period was too short.
- **Scaling did not trigger.** The CPU had not stayed above the target long enough. Scaling uses CloudWatch metrics that take a few minutes to update.

## What I learned

- Why the web servers sit behind a load balancer and only accept traffic from it.
- The difference between EC2 status checks and ELB health checks, and why the ASG should use ELB health checks.
- How target tracking scaling works and why a minimum of 2 instances across 2 AZs gives high availability.

## Cleanup

To avoid charges, I deleted resources in this order: Auto Scaling Group, Application Load Balancer, Target Group, Launch Template, then the security groups.

## Cost note

The ALB is billed hourly even with little traffic, so run this project only while testing and delete it afterwards.
