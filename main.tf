locals {
  name_prefix          = lower(replace(var.project_name, " ", "-"))
  cpu_stress_user_data = <<-USER_DATA
#!/bin/bash
cat >/etc/systemd/system/cpu-stress-lab.service <<'EOF'
[Unit]
Description=CPU stress loop for CloudWatch alarm lab
After=network-online.target

[Service]
Type=simple
ExecStart=/bin/bash -c 'while true; do timeout 360 yes >/dev/null; sleep 30; done'
Restart=always

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now cpu-stress-lab.service
  USER_DATA
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_ssm_parameter" "amazon_linux_2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "lab" {
  name        = "${local.name_prefix}-ec2-sg"
  description = "Security group for the CPU alarm lab EC2 instance."
  vpc_id      = data.aws_vpc.default.id

  egress {
    description = "Allow outbound traffic for package updates and AWS services."
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-ec2-sg"
  })
}

resource "aws_instance" "lab" {
  ami                         = data.aws_ssm_parameter.amazon_linux_2023.value
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.lab.id]
  associate_public_ip_address = true

  user_data = var.enable_cpu_stress_test ? local.cpu_stress_user_data : null

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-ec2"
  })
}

resource "aws_sns_topic" "cpu_alarm" {
  name = "${local.name_prefix}-cpu-alerts"

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-cpu-alerts"
  })
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.cpu_alarm.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "ec2_cpu_high" {
  alarm_name          = "${local.name_prefix}-${aws_instance.lab.id}-cpu-high"
  alarm_description   = "Send an email alert when EC2 CPU is greater than ${var.cpu_threshold}% for 5 consecutive minutes."
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_threshold
  period              = 300
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.lab.id
  }

  alarm_actions = [aws_sns_topic.cpu_alarm.arn]
  ok_actions    = [aws_sns_topic.cpu_alarm.arn]

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-${aws_instance.lab.id}-cpu-high"
  })
}
