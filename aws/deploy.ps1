# Despliega los 4 microservicios en AWS: ECR + ECS Fargate + EFS + CloudWatch
# Uso: powershell -ExecutionPolicy Bypass -File aws\deploy.ps1
$env:Path += ";C:\Program Files\Amazon\AWSCLIV2"
$region = aws configure get region
if (-not $region) { $region = "us-east-1" }
$env:AWS_DEFAULT_REGION = $region

$apis = [ordered]@{ "users-api" = 8000; "auth-api" = 8001; "orders-api" = 8002; "products-api" = 8003 }
$cluster = "microservicios"
$account = aws sts get-caller-identity --query Account --output text
$registry = "$account.dkr.ecr.$region.amazonaws.com"
$tmp = "$PSScriptRoot\tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null

function Save-Json($obj, $file) {
    [IO.File]::WriteAllText($file, ($obj | ConvertTo-Json -Depth 10))
    "file://$file"
}

Write-Host "== 1. Imagenes Docker en ECR"
$pw = aws ecr get-login-password
docker login --username AWS --password $pw $registry
foreach ($api in $apis.Keys) {
    aws ecr describe-repositories --repository-names $api 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { aws ecr create-repository --repository-name $api | Out-Null }
    docker build -t "$registry/${api}:latest" "$PSScriptRoot\..\$api"
    docker push "$registry/${api}:latest"
}

Write-Host "== 2. Roles IAM (rol vinculado de ECS y rol de ejecucion de tareas)"
aws iam create-service-linked-role --aws-service-name ecs.amazonaws.com 2>$null | Out-Null
$roleArn = aws iam get-role --role-name ecsTaskExecutionRole --query Role.Arn --output text 2>$null
if ($LASTEXITCODE -ne 0) {
    $trust = Save-Json @{ Version = "2012-10-17"; Statement = @(@{ Effect = "Allow"; Principal = @{ Service = "ecs-tasks.amazonaws.com" }; Action = "sts:AssumeRole" }) } "$tmp\trust.json"
    $roleArn = aws iam create-role --role-name ecsTaskExecutionRole --assume-role-policy-document $trust --query Role.Arn --output text
    aws iam attach-role-policy --role-name ecsTaskExecutionRole --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
    Start-Sleep 10
}

Write-Host "== 3. Red: VPC por defecto, subredes y grupo de seguridad"
$vpc = aws ec2 describe-vpcs --filters Name=is-default,Values=true --query "Vpcs[0].VpcId" --output text
$subnets = (aws ec2 describe-subnets --filters "Name=vpc-id,Values=$vpc" "Name=availability-zone,Values=${region}a,${region}b" --query "Subnets[].SubnetId" --output text) -split '\s+'
$sg = aws ec2 describe-security-groups --filters Name=group-name,Values=microservicios-sg "Name=vpc-id,Values=$vpc" --query "SecurityGroups[0].GroupId" --output text
if ($sg -eq "None") {
    $sg = aws ec2 create-security-group --group-name microservicios-sg --description "Microservicios Fargate" --vpc-id $vpc --query GroupId --output text
    aws ec2 authorize-security-group-ingress --group-id $sg --protocol tcp --port 8000-8003 --cidr 0.0.0.0/0 | Out-Null
    aws ec2 authorize-security-group-ingress --group-id $sg --protocol tcp --port 2049 --source-group $sg | Out-Null
}

Write-Host "== 4. EFS con un access point (carpeta) por microservicio"
$efs = aws efs describe-file-systems --creation-token microservicios --query "FileSystems[0].FileSystemId" --output text
if ($efs -eq "None") {
    $efs = aws efs create-file-system --creation-token microservicios --tags "Key=Name,Value=microservicios" --query FileSystemId --output text
    do { Start-Sleep 5 } while ((aws efs describe-file-systems --file-system-id $efs --query "FileSystems[0].LifeCycleState" --output text) -ne "available")
    foreach ($s in $subnets) { aws efs create-mount-target --file-system-id $efs --subnet-id $s --security-groups $sg | Out-Null }
}
do { Start-Sleep 5 } while ((aws efs describe-mount-targets --file-system-id $efs --query "length(MountTargets[?LifeCycleState!='available'])" --output text) -ne "0")
$ap = @{}
foreach ($api in $apis.Keys) {
    $id = aws efs describe-access-points --file-system-id $efs --query "AccessPoints[?Name=='$api'].AccessPointId | [0]" --output text
    if ($id -eq "None") {
        $id = aws efs create-access-point --file-system-id $efs --tags "Key=Name,Value=$api" --posix-user "Uid=0,Gid=0" --root-directory "Path=/$api,CreationInfo={OwnerUid=0,OwnerGid=0,Permissions=755}" --query AccessPointId --output text
    }
    $ap[$api] = $id
}

Write-Host "== 5. Cluster ECS, definiciones de tarea y servicios Fargate"
aws ecs create-cluster --cluster-name $cluster | Out-Null
$net = "awsvpcConfiguration={subnets=[$($subnets -join ',')],securityGroups=[$sg],assignPublicIp=ENABLED}"
foreach ($api in $apis.Keys) {
    aws logs create-log-group --log-group-name "/ecs/$api" 2>$null
    $mem = if ($api -eq "auth-api") { "1024" } else { "512" }
    $td = Save-Json @{
        family = $api; networkMode = "awsvpc"; requiresCompatibilities = @("FARGATE")
        cpu = "256"; memory = $mem; executionRoleArn = $roleArn
        containerDefinitions = @(@{
            name = $api; image = "$registry/${api}:latest"; essential = $true
            portMappings = @(@{ containerPort = $apis[$api]; protocol = "tcp" })
            mountPoints = @(@{ sourceVolume = "data"; containerPath = "/data" })
            logConfiguration = @{ logDriver = "awslogs"; options = @{ "awslogs-group" = "/ecs/$api"; "awslogs-region" = $region; "awslogs-stream-prefix" = "ecs" } }
        })
        volumes = @(@{ name = "data"; efsVolumeConfiguration = @{ fileSystemId = $efs; transitEncryption = "ENABLED"; authorizationConfig = @{ accessPointId = $ap[$api]; iam = "DISABLED" } } })
    } "$tmp\$api-task.json"
    $tdArn = aws ecs register-task-definition --cli-input-json $td --query taskDefinition.taskDefinitionArn --output text
    if ((aws ecs describe-services --cluster $cluster --services $api --query "services[0].status" --output text) -eq "ACTIVE") {
        aws ecs update-service --cluster $cluster --service $api --task-definition $tdArn --force-new-deployment | Out-Null
    } else {
        aws ecs create-service --cluster $cluster --service-name $api --task-definition $tdArn --desired-count 1 --launch-type FARGATE --platform-version LATEST --network-configuration $net | Out-Null
    }
}

Write-Host "== 6. Esperando a que los servicios esten estables..."
aws ecs wait services-stable --cluster $cluster --services $apis.Keys
& "$PSScriptRoot\ips.ps1"
