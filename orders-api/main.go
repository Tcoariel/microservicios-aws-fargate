package main

import (
	"database/sql"

	"github.com/gin-gonic/gin"
	swaggerFiles "github.com/swaggo/files"
	ginSwagger "github.com/swaggo/gin-swagger"
	_ "modernc.org/sqlite"

	_ "orders-api/docs"
)

type Order struct {
	ID       int64   `json:"id"`
	Product  string  `json:"product"`
	Quantity int     `json:"quantity"`
	Total    float64 `json:"total"`
	Status   string  `json:"status"`
	Date     string  `json:"date"`
}

type OrderInput struct {
	Product  string  `json:"product" example:"Laptop"`
	Quantity int     `json:"quantity" example:"2"`
	Total    float64 `json:"total" example:"1500"`
}

type StatusInput struct {
	Status string `json:"status" example:"enviado"`
}

var db *sql.DB

func findOrder(id any) (Order, error) {
	var o Order
	err := db.QueryRow("SELECT id, product, quantity, total, status, date FROM orders WHERE id = ?", id).
		Scan(&o.ID, &o.Product, &o.Quantity, &o.Total, &o.Status, &o.Date)
	return o, err
}

// @Summary Crear pedido
// @Param pedido body OrderInput true "Pedido"
// @Success 201 {object} Order
// @Router /orders [post]
func createOrder(c *gin.Context) {
	var in OrderInput
	c.BindJSON(&in)
	res, _ := db.Exec("INSERT INTO orders (product, quantity, total, status) VALUES (?, ?, ?, 'pendiente')",
		in.Product, in.Quantity, in.Total)
	id, _ := res.LastInsertId()
	o, _ := findOrder(id)
	c.JSON(201, o)
}

// @Summary Consultar todos los pedidos
// @Success 200 {array} Order
// @Router /orders [get]
func listOrders(c *gin.Context) {
	rows, _ := db.Query("SELECT id, product, quantity, total, status, date FROM orders")
	defer rows.Close()
	orders := []Order{}
	for rows.Next() {
		var o Order
		rows.Scan(&o.ID, &o.Product, &o.Quantity, &o.Total, &o.Status, &o.Date)
		orders = append(orders, o)
	}
	c.JSON(200, orders)
}

// @Summary Consultar un pedido
// @Param id path int true "ID del pedido"
// @Success 200 {object} Order
// @Router /orders/{id} [get]
func getOrder(c *gin.Context) {
	o, err := findOrder(c.Param("id"))
	if err != nil {
		c.JSON(404, gin.H{"error": "Pedido no encontrado"})
		return
	}
	c.JSON(200, o)
}

// @Summary Actualizar el estado de un pedido
// @Param id path int true "ID del pedido"
// @Param estado body StatusInput true "Nuevo estado"
// @Success 200 {object} Order
// @Router /orders/{id} [put]
func updateStatus(c *gin.Context) {
	var in StatusInput
	c.BindJSON(&in)
	db.Exec("UPDATE orders SET status = ? WHERE id = ?", in.Status, c.Param("id"))
	getOrder(c)
}

// @Summary Eliminar pedido
// @Param id path int true "ID del pedido"
// @Success 200 {object} map[string]string
// @Router /orders/{id} [delete]
func deleteOrder(c *gin.Context) {
	res, _ := db.Exec("DELETE FROM orders WHERE id = ?", c.Param("id"))
	if n, _ := res.RowsAffected(); n == 0 {
		c.JSON(404, gin.H{"error": "Pedido no encontrado"})
		return
	}
	c.JSON(200, gin.H{"message": "Pedido eliminado"})
}

// @title Orders API
// @version 1.0
func main() {
	db, _ = sql.Open("sqlite", "/data/orders.db")
	db.Exec(`CREATE TABLE IF NOT EXISTS orders (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		product TEXT, quantity INTEGER, total REAL, status TEXT,
		date TEXT DEFAULT CURRENT_TIMESTAMP)`)

	r := gin.Default()
	r.POST("/orders", createOrder)
	r.GET("/orders", listOrders)
	r.GET("/orders/:id", getOrder)
	r.PUT("/orders/:id", updateStatus)
	r.DELETE("/orders/:id", deleteOrder)
	r.GET("/docs/*any", ginSwagger.WrapHandler(swaggerFiles.Handler))

	r.Run(":8002")
}
