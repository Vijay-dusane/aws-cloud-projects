#!/bin/bash
# EC2 user data for the Auto Scaling web tier (Amazon Linux 2023)
# Installs Apache and publishes a page showing which instance served the request.

dnf update -y
dnf install -y httpd
systemctl enable --now httpd

# IMDSv2: get a session token, then read instance metadata
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/placement/availability-zone)

cat > /var/www/html/index.html <<EOF
<!DOCTYPE html>
<html>
<head><title>Project 2 - ALB + Auto Scaling</title></head>
<body style="font-family: Arial, sans-serif; text-align: center; margin-top: 80px;">
  <h1>Highly Available Web Tier on AWS</h1>
  <p>Served by instance: <strong>$INSTANCE_ID</strong></p>
  <p>Availability Zone: <strong>$AZ</strong></p>
</body>
</html>
EOF
