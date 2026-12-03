FROM golang:1.23-alpine AS build
WORKDIR /app
RUN go install github.com/swaggo/swag/cmd/swag@v1.16.4
COPY . .
RUN swag init && go mod tidy && go build -o orders-api .

FROM alpine:3.20
WORKDIR /app
COPY --from=build /app/orders-api .
RUN mkdir -p /data
EXPOSE 8002
CMD ["./orders-api"]
