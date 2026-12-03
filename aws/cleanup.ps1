# Elimina todos los recursos de AWS creados por deploy.ps1
$env:Path += ";C:\Program Files\Amazon\AWSCLIV2"
$apis = @("users-api", "auth-api", "orders-api", "products-api")
$cluster = "microservicios"

foreach ($api in $apis) { aws ecs delete-service --cluster $cluster --service $api --force | Out-Null }
aws ecs wait services-inactive --cluster $cluster --services $apis
foreach ($api in $apis) {
    foreach ($td in (aws ecs list-task-definitions --family-prefix $api --query "taskDefinitionArns" --output text) -split '\s+') {
        if ($td) { aws ecs deregister-task-definition --task-definition $td | Out-Null }
    }
    aws ecr delete-repository --repository-name $api --force | Out-Null
    aws logs delete-log-group --log-group-name "/ecs/$api"
}
aws ecs delete-cluster --cluster $cluster | Out-Null

$efs = aws efs describe-file-systems --creation-token microservicios --query "FileSystems[0].FileSystemId" --output text
if ($efs -ne "None") {
    foreach ($id in (aws efs describe-access-points --file-system-id $efs --query "AccessPoints[].AccessPointId" --output text) -split '\s+') {
        if ($id) { aws efs delete-access-point --access-point-id $id }
    }
    foreach ($id in (aws efs describe-mount-targets --file-system-id $efs --query "MountTargets[].MountTargetId" --output text) -split '\s+') {
        if ($id) { aws efs delete-mount-target --mount-target-id $id }
    }
    do { Start-Sleep 10 } while ((aws efs describe-mount-targets --file-system-id $efs --query "length(MountTargets)" --output text) -ne "0")
    aws efs delete-file-system --file-system-id $efs
}

$sg = aws ec2 describe-security-groups --filters Name=group-name,Values=microservicios-sg --query "SecurityGroups[0].GroupId" --output text
if ($sg -ne "None") {
    do { Start-Sleep 10; aws ec2 delete-security-group --group-id $sg 2>$null } while ($LASTEXITCODE -ne 0)
}
Write-Host "Recursos eliminados."
