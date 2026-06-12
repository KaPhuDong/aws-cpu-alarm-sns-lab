# AWS CPU Alarm via SNS - Session 03

## Mục Tiêu

Triển khai bằng Terraform bài lab: gửi email alert qua Amazon SNS khi CPU của EC2 lớn hơn `80%` trong `5 phút`.

Yêu cầu trong slide:

- Tạo SNS Topic và Email Subscription
- Tạo CloudWatch Alarm cho metric EC2 `CPUUtilization`
- Điều kiện alarm: CPU greater than `80%`
- Period: `5 minutes`
- Evaluation: `1 out of 1 datapoints`
- Gửi notification đến SNS Topic khi alarm chuyển sang trạng thái `ALARM`
- Có recovery notification khi alarm quay về trạng thái `OK`

Trong phiên bản Terraform này, EC2 instance cũng được tạo tự động. Không cần nhập `instance_id` thủ công.

## Kiến Trúc

```text
Terraform
   |
   |-- Default VPC/Subnet lookup
   |-- Security Group
   |-- EC2 Instance
   |-- SNS Topic
   |-- SNS Email Subscription
   `-- CloudWatch Alarm
          |
          `-- Alarm action publish to SNS Topic
                    |
                    `-- Email notification
```

## Source Terraform

### `versions.tf`

Khai báo Terraform version và AWS provider.

```hcl
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
```

Provider dùng biến `aws_region`, mặc định là `ap-southeast-1`.

### `variables.tf`

Khai báo các input chính:

- `aws_region`: region triển khai tài nguyên AWS
- `project_name`: prefix đặt tên tài nguyên
- `alert_email`: email nhận cảnh báo SNS
- `instance_type`: loại EC2 instance, mặc định `t3.micro`
- `cpu_threshold`: ngưỡng CPU alarm, mặc định `80`
- `enable_cpu_stress_test`: bật/tắt script tạo CPU load để test alarm
- `tags`: tag chung cho tài nguyên

Không còn biến `instance_id` vì Terraform tự tạo EC2 và dùng ID của instance đó cho CloudWatch alarm.

### `main.tf`

Các cấu hình đã triển khai:

1. Lấy default VPC:

```hcl
data "aws_vpc" "default" {
  default = true
}
```

2. Lấy danh sách subnet trong default VPC:

```hcl
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}
```

3. Lấy AMI Amazon Linux 2023 mới nhất từ SSM Parameter Store:

```hcl
data "aws_ssm_parameter" "amazon_linux_2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
```

4. Tạo Security Group cho EC2:

```hcl
resource "aws_security_group" "lab" {
  name   = "${local.name_prefix}-ec2-sg"
  vpc_id = data.aws_vpc.default.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
```

Security group chỉ mở outbound. Lab này không cần SSH inbound để hoàn thành yêu cầu alarm.

5. Tạo EC2 instance:

```hcl
resource "aws_instance" "lab" {
  ami                    = data.aws_ssm_parameter.amazon_linux_2023.value
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnets.default.ids[0]
  vpc_security_group_ids = [aws_security_group.lab.id]
}
```

Nếu `enable_cpu_stress_test = true`, Terraform truyền `user_data` để instance tự chạy service tạo CPU load. Tùy chọn này giúp test alarm mà không cần SSH thủ công.

6. Tạo SNS Topic:

```hcl
resource "aws_sns_topic" "cpu_alarm" {
  name = "${local.name_prefix}-cpu-alerts"
}
```

7. Tạo Email Subscription:

```hcl
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.cpu_alarm.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
```

Lưu ý: AWS yêu cầu người nhận bấm confirm trong email. Terraform tạo subscription được, nhưng không thể tự confirm thay người nhận.

8. Tạo CloudWatch Alarm:

```hcl
resource "aws_cloudwatch_metric_alarm" "ec2_cpu_high" {
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.cpu_threshold
  period              = 300
  evaluation_periods  = 1
  datapoints_to_alarm = 1

  dimensions = {
    InstanceId = aws_instance.lab.id
  }

  alarm_actions = [aws_sns_topic.cpu_alarm.arn]
  ok_actions    = [aws_sns_topic.cpu_alarm.arn]
}
```

Cấu hình này đúng với yêu cầu bài lab:

- CPU greater than `80%`
- Period `300` giây, tương đương `5 phút`
- Evaluation `1/1 datapoint`
- Gửi notification qua SNS khi `ALARM`
- Gửi recovery notification khi `OK`

### `outputs.tf`

Các output sau khi apply:

- `sns_topic_arn`: ARN của SNS Topic
- `instance_id`: ID của EC2 instance được tạo tự động
- `instance_public_ip`: public IP của EC2 instance
- `email_subscription_arn`: ARN hoặc trạng thái pending confirmation của email subscription
- `cloudwatch_alarm_name`: tên CloudWatch Alarm

### `terraform.tfvars.example`

File mẫu để nhập biến:

```hcl
aws_region   = "ap-southeast-1"
project_name = "xbrain-cpu-alarm-lab"
alert_email  = "student@example.com"

enable_cpu_stress_test = false
```

## Cách Chạy

Tạo file biến từ file mẫu:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Sửa `terraform.tfvars`, thay `alert_email` bằng email thật:

```hcl
alert_email = "your-email@example.com"
```

Khởi tạo provider:

```powershell
terraform init
```

Kiểm tra plan:

```powershell
terraform plan
```

Triển khai:

```powershell
terraform apply
```

Sau khi apply, mở email từ AWS Notifications và bấm confirm subscription. Nếu chưa confirm, CloudWatch Alarm vẫn publish đến SNS nhưng email sẽ chưa nhận được notification.

## Kết Quả Cấu Hình

Sau khi chạy `terraform apply`, Terraform tạo các tài nguyên:

- EC2 instance Amazon Linux 2023
- Security Group cho EC2
- SNS Topic nhận alarm event
- SNS Email Subscription
- CloudWatch Alarm monitor metric `CPUUtilization` của EC2 vừa tạo

CloudWatch Alarm được gắn với EC2 bằng:

```hcl
dimensions = {
  InstanceId = aws_instance.lab.id
}
```

Vì vậy toàn bộ flow được tự động hóa, không cần copy `instance_id` từ AWS Console.

## Kiểm Tra Alarm

Có hai cách test:

1. Bật tự động tạo CPU load:

```hcl
enable_cpu_stress_test = true
```

Sau đó chạy lại:

```powershell
terraform apply
```

EC2 sẽ chạy service tạo CPU load. Sau khoảng vài phút, CloudWatch Alarm có thể chuyển sang `ALARM` nếu CPU vượt ngưỡng.

2. Không bật stress test:

Giữ:

```hcl
enable_cpu_stress_test = false
```

Khi đó alarm vẫn được tạo đúng cấu hình, nhưng có thể không chuyển sang `ALARM` nếu EC2 không có tải CPU cao.

## Ảnh Minh Chứng

### 1. Terraform init thành công

![Terraform init success](imgs/01-terraform-init-success.png)

Mô tả: màn hình terminal chạy `terraform init` thành công và tải AWS provider.

### 2. Terraform plan

![Terraform plan](imgs/02-terraform-plan.png)

Mô tả: màn hình `terraform plan` hiển thị các tài nguyên sẽ được tạo: EC2, Security Group, SNS Topic, SNS Subscription, CloudWatch Alarm.

### 3. Terraform apply thành công

![Terraform apply success](imgs/03-terraform-apply-success.png)

Mô tả: màn hình `terraform apply` hoàn tất và hiển thị các output như `instance_id`, `sns_topic_arn`, `cloudwatch_alarm_name`.

### 4. EC2 instance đã được tạo

![EC2 instance created](imgs/04-ec2-instance-created.png)

Mô tả: AWS Console EC2 hiển thị instance được Terraform tạo, trạng thái `running`.

### 5. SNS Topic đã được tạo

![SNS topic created](imgs/05-sns-topic-created.png)

Mô tả: AWS Console SNS hiển thị topic `${project_name}-cpu-alerts`.

### 6. Email subscription pending hoặc confirmed

![SNS email subscription](imgs/06-sns-email-subscription.png)

Mô tả: SNS subscription email ở trạng thái `Pending confirmation` hoặc `Confirmed`.

### 7. Email xác nhận SNS

![SNS confirmation email](imgs/07-sns-confirmation-email.png)

Mô tả: email AWS Notifications yêu cầu confirm subscription.

### 8. CloudWatch Alarm đã được tạo

![CloudWatch alarm created](imgs/08-cloudwatch-alarm-created.png)

Mô tả: CloudWatch Alarm monitor metric `CPUUtilization` của EC2 instance.

### 9. CloudWatch Alarm conditions

![CloudWatch alarm conditions](imgs/09-cloudwatch-alarm-conditions.png)

Mô tả: phần điều kiện alarm hiển thị threshold `CPUUtilization > 80`, period `5 minutes`, evaluation `1 out of 1`.

### 10. Email alert khi alarm

![Alarm email notification](imgs/10-alarm-email-notification.png)

Mô tả: email nhận được khi CloudWatch Alarm chuyển sang trạng thái `ALARM`.

### 11. Email recovery khi OK

![OK email notification](imgs/11-ok-email-notification.png)

Mô tả: email nhận được khi CloudWatch Alarm quay về trạng thái `OK`.

## Validate

Đã kiểm tra cấu hình Terraform:

```powershell
terraform fmt
terraform validate
```

Kết quả:

```text
Success! The configuration is valid.
```

## Cleanup

Xóa toàn bộ tài nguyên lab:

```powershell
terraform destroy
```
