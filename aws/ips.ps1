# Muestra la URL publica de cada microservicio (la IP cambia cada vez que se reemplaza una tarea)
$env:Path += ";C:\Program Files\Amazon\AWSCLIV2"
$apis = [ordered]@{ "users-api" = 8000; "auth-api" = 8001; "orders-api" = 8002; "products-api" = 8003 }
foreach ($api in $apis.Keys) {
    $task = aws ecs list-tasks --cluster microservicios --service-name $api --desired-status RUNNING --query "taskArns[0]" --output text
    $eni = aws ecs describe-tasks --cluster microservicios --tasks $task --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text
    $ip = aws ec2 describe-network-interfaces --network-interface-ids $eni --query "NetworkInterfaces[0].Association.PublicIp" --output text
    "{0,-13} http://{1}:{2}" -f $api, $ip, $apis[$api]
}
