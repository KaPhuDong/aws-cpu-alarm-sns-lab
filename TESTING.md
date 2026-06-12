# Hướng Dẫn Test Lab CPU Alarm SNS

File này hướng dẫn kiểm tra end-to-end sau khi đã viết Terraform cho bài lab Session 03.

## 1. Chuẩn Bị

Tạo file biến:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Sửa `terraform.tfvars`:

```hcl
aws_region   = "ap-southeast-1"
project_name = "xbrain-cpu-alarm-lab"
alert_email  = "your-email@example.com"

enable_cpu_stress_test = false
```

## 2. Deploy Lần Đầu

Chạy:

```powershell
terraform init
terraform plan
terraform apply
```

Sau khi apply thành công, kiểm tra output:

- `instance_id`
- `instance_public_ip`
- `sns_topic_arn`
- `email_subscription_arn`
- `cloudwatch_alarm_name`

## 3. Confirm SNS Email

Mở email từ AWS Notifications.

Bấm link `Confirm subscription`.

Vào AWS Console:

```text
SNS -> Topics -> xbrain-cpu-alarm-lab-cpu-alerts -> Subscriptions
```

Kết quả mong đợi:

```text
Subscription status = Confirmed
```

Nếu chưa confirm, CloudWatch vẫn gửi event đến SNS nhưng email sẽ không nhận được cảnh báo.

## 4. Kiểm Tra Tài Nguyên Được Tạo

### EC2

Vào:

```text
EC2 -> Instances
```

Kết quả mong đợi:

- Có instance tên `xbrain-cpu-alarm-lab-ec2`
- Trạng thái `Running`
- Instance ID trùng với output `instance_id`

### SNS Topic

Vào:

```text
SNS -> Topics
```

Kết quả mong đợi:

- Có topic `xbrain-cpu-alarm-lab-cpu-alerts`
- Có email subscription đã confirm

### CloudWatch Alarm

Vào:

```text
CloudWatch -> Alarms -> All alarms
```

Kết quả mong đợi:

- Có alarm tên dạng `xbrain-cpu-alarm-lab-i-xxxxxxxxxxxxxxxxx-cpu-high`
- Metric: `CPUUtilization`
- Namespace: `AWS/EC2`
- Dimension: `InstanceId = instance_id`
- Threshold: `CPUUtilization > 80`
- Period: `5 minutes`
- Evaluation: `1 out of 1 datapoints`
- Alarm action: SNS topic `xbrain-cpu-alarm-lab-cpu-alerts`

## 5. Test Alarm Tự Động Bằng CPU Stress

Sửa `terraform.tfvars`:

```hcl
enable_cpu_stress_test = true
```

Apply lại:

```powershell
terraform apply
```

Terraform sẽ update EC2 `user_data`. Nếu instance không tự chạy lại user data do AWS không chạy lại user data trên instance đã tồn tại, có hai cách:

1. Recreate instance bằng Terraform:

```powershell
terraform apply -replace="aws_instance.lab"
```

2. Hoặc destroy/apply lại toàn bộ lab:

```powershell
terraform destroy
terraform apply
```

Sau khi instance mới chạy, chờ khoảng `5-10 phút` để CloudWatch nhận metric CPU.

Kết quả mong đợi:

```text
CloudWatch Alarm state = ALARM
```

Email nhận được:

```text
ALARM: "xbrain-cpu-alarm-lab-i-xxxxxxxxxxxxxxxxx-cpu-high"
```

## 6. Test Recovery OK

Tắt stress test:

```hcl
enable_cpu_stress_test = false
```

Apply recreate instance:

```powershell
terraform apply -replace="aws_instance.lab"
```

Chờ thêm vài phút để CPU giảm xuống dưới ngưỡng.

Kết quả mong đợi:

```text
CloudWatch Alarm state = OK
```

Email nhận được:

```text
OK: "xbrain-cpu-alarm-lab-i-xxxxxxxxxxxxxxxxx-cpu-high"
```

## 7. Ảnh Cần Chụp Khi Test

Lưu ảnh vào thư mục `imgs/` theo tên:

```text
01-terraform-init-success.png
02-terraform-plan.png
03-terraform-apply-success.png
04-ec2-instance-created.png
05-sns-topic-created.png
06-sns-email-subscription.png
07-sns-confirmation-email.png
08-cloudwatch-alarm-created.png
09-cloudwatch-alarm-conditions.png
10-alarm-email-notification.png
11-ok-email-notification.png
```

## 8. Cleanup

Sau khi test xong:

```powershell
terraform destroy
```

Kết quả mong đợi:

```text
Destroy complete!
```
