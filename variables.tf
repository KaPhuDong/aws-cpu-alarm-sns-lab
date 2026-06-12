variable "aws_region" {
  description = "AWS Region where the EC2 instance, SNS topic, and CloudWatch alarm are managed."
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Name prefix used for lab resources."
  type        = string
  default     = "xbrain-cpu-alarm-lab"
}

variable "alert_email" {
  description = "Email address that receives the SNS alarm notification."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type created for this lab."
  type        = string
  default     = "t3.micro"
}

variable "cpu_threshold" {
  description = "CPU utilization percentage that triggers the alarm."
  type        = number
  default     = 80
}

variable "enable_cpu_stress_test" {
  description = "When true, the EC2 instance starts a simple CPU load loop so the alarm can enter ALARM state automatically."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common tags for supported resources."
  type        = map(string)
  default = {
    Lab = "session-03"
  }
}
