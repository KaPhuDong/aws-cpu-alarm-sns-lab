output "sns_topic_arn" {
  description = "SNS topic ARN used by the CloudWatch alarm."
  value       = aws_sns_topic.cpu_alarm.arn
}

output "instance_id" {
  description = "EC2 instance ID created and monitored by the CloudWatch alarm."
  value       = aws_instance.lab.id
}

output "instance_public_ip" {
  description = "Public IP address of the lab EC2 instance."
  value       = aws_instance.lab.public_ip
}

output "email_subscription_arn" {
  description = "SNS email subscription ARN. It remains PendingConfirmation until the email recipient confirms."
  value       = aws_sns_topic_subscription.email.arn
}

output "cloudwatch_alarm_name" {
  description = "CloudWatch alarm name for the EC2 CPU check."
  value       = aws_cloudwatch_metric_alarm.ec2_cpu_high.alarm_name
}
