# Microservicios en AWS ECS con Fargate

Este proyecto tiene 4 APIs hechas en lenguajes diferentes. Cada una tiene su propia base de datos SQLite y corre en su propio contenedor de Docker.

| API | Lenguaje | Puerto | Base de datos |
|---|---|---|---|
| Users | Python (FastAPI) | 8000 | users.db |
| Auth | Java (Spring Boot) | 8001 | auth.db |
| Orders | Go (Gin) | 8002 | orders.db |
| Products | JavaScript (Express) | 8003 | products.db |

## Cómo ejecutarlo

Necesitas tener Docker instalado. En la carpeta del proyecto ejecuta:

```
docker compose up -d --build
```

Para ver si los contenedores están corriendo:

```
docker compose ps
```

Para ver los logs:

```
docker compose logs
```

Para detener todo:

```
docker compose down
```

## Probar las APIs

Cada API tiene una página de Swagger donde se pueden probar los endpoints:

- Users: http://localhost:8000/docs
- Auth: http://localhost:8001/docs
- Orders: http://localhost:8002/docs/index.html
- Products: http://localhost:8003/docs

Para probar uno, le das clic, luego a **Try it out** y después a **Execute**.

## Endpoints

**Users (8000)**
- `POST /users` registrar usuario
- `GET /users` ver todos los usuarios
- `GET /users/{id}` ver un usuario
- `PUT /users/{id}` actualizar usuario
- `DELETE /users/{id}` eliminar usuario

**Auth (8001)**
- `GET /health` ver si la API está funcionando
- `POST /login` iniciar sesión (usuario de prueba: `admin` / `1234`)

**Orders (8002)**
- `POST /orders` crear pedido
- `GET /orders` ver todos los pedidos
- `GET /orders/{id}` ver un pedido
- `PUT /orders/{id}` cambiar el estado del pedido
- `DELETE /orders/{id}` eliminar pedido

**Products (8003)**
- `POST /products` registrar producto
- `GET /products` ver todos los productos
- `GET /products/{id}` ver un producto
- `PUT /products/{id}` actualizar producto
- `DELETE /products/{id}` eliminar producto

## Persistencia

Las bases de datos se guardan en volúmenes de Docker, uno para cada API. Por eso, si detengo o borro los contenedores, los datos no se pierden.

Para comprobarlo:

```
docker compose down
docker compose up -d
```

Y los datos que había guardado siguen ahí.


## Despliegue en AWS (ECR + ECS Fargate + EFS)

### Arquitectura

```
Internet ──► Security Group (puertos 8000-8003)
              │
   Cluster ECS "microservicios" (Fargate, IP pública por tarea)
   ├── servicio users-api    :8000 ──► EFS access point /users-api    (users.db)
   ├── servicio auth-api     :8001 ──► EFS access point /auth-api     (auth.db)
   ├── servicio orders-api   :8002 ──► EFS access point /orders-api   (orders.db)
   └── servicio products-api :8003 ──► EFS access point /products-api (products.db)

Imágenes: un repositorio ECR por API.  Logs: CloudWatch /ecs/<api>.
```

Cada servicio monta en `/data` su propio access point de EFS, así cada API tiene su propia base de datos SQLite y los datos no se pierden aunque la tarea se reemplace.

### Requisitos

- Docker Desktop encendido.
- AWS CLI v2 configurado con `aws configure` (Access Key, Secret Key y región, por ejemplo `us-east-1`).

### Desplegar

```
powershell -ExecutionPolicy Bypass -File aws\deploy.ps1
```

El script `aws/deploy.ps1` hace todo en orden:

1. Crea un repositorio ECR por API, construye las imágenes y las sube.
2. Crea el rol IAM `ecsTaskExecutionRole`.
3. Crea el grupo de seguridad `microservicios-sg` (puertos 8000-8003 abiertos y 2049 para EFS).
4. Crea el sistema de archivos EFS y un access point para cada API.
5. Crea el cluster ECS, las 4 definiciones de tarea y los 4 servicios Fargate.
6. Al final muestra la URL pública de cada API.

Para ver de nuevo las URLs (cambian si la tarea se reinicia):

```
powershell -ExecutionPolicy Bypass -File aws\ips.ps1
```

### Probar persistencia en AWS

1. Crear un usuario, pedido o producto en la URL pública.
2. Reiniciar la tarea: `aws ecs update-service --cluster microservicios --service users-api --force-new-deployment`
3. Esperar a que la nueva tarea esté corriendo, ver la nueva IP con `aws\ips.ps1` y consultar de nuevo: los datos siguen ahí.

### Logs

En la consola de AWS: **CloudWatch > Log groups > /ecs/users-api** (y lo mismo para las otras APIs).

### Eliminar todo

```
powershell -ExecutionPolicy Bypass -File aws\cleanup.ps1
```
