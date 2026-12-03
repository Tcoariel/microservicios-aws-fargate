const express = require("express");
const Database = require("better-sqlite3");
const swaggerUi = require("swagger-ui-express");
const swaggerJsdoc = require("swagger-jsdoc");

const app = express();
app.use(express.json());

const db = new Database("/data/products.db");
db.exec(`CREATE TABLE IF NOT EXISTS products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT, price REAL, description TEXT, stock INTEGER)`);

const spec = swaggerJsdoc({
  definition: { openapi: "3.0.0", info: { title: "Products API", version: "1.0" } },
  apis: [__filename],
});
app.use("/docs", swaggerUi.serve, swaggerUi.setup(spec));

/**
 * @openapi
 * components:
 *   schemas:
 *     Product:
 *       type: object
 *       properties:
 *         name: { type: string, example: Mouse }
 *         price: { type: number, example: 25.5 }
 *         description: { type: string, example: Inalambrico }
 *         stock: { type: integer, example: 10 }
 */

/**
 * @openapi
 * /products:
 *   post:
 *     summary: Registrar producto
 *     requestBody:
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Product' }
 *     responses:
 *       201: { description: Producto creado }
 */
app.post("/products", (req, res) => {
  const { name, price, description, stock } = req.body;
  const r = db.prepare("INSERT INTO products (name, price, description, stock) VALUES (?, ?, ?, ?)")
    .run(name, price, description, stock);
  res.status(201).json({ id: r.lastInsertRowid, name, price, description, stock });
});

/**
 * @openapi
 * /products:
 *   get:
 *     summary: Consultar todos los productos
 *     responses:
 *       200: { description: Lista de productos }
 */
app.get("/products", (req, res) => {
  res.json(db.prepare("SELECT * FROM products").all());
});

/**
 * @openapi
 * /products/{id}:
 *   get:
 *     summary: Consultar un producto
 *     parameters:
 *       - { name: id, in: path, required: true, schema: { type: integer } }
 *     responses:
 *       200: { description: Producto encontrado }
 */
app.get("/products/:id", (req, res) => {
  const p = db.prepare("SELECT * FROM products WHERE id = ?").get(req.params.id);
  if (!p) return res.status(404).json({ error: "Producto no encontrado" });
  res.json(p);
});

/**
 * @openapi
 * /products/{id}:
 *   put:
 *     summary: Actualizar producto
 *     parameters:
 *       - { name: id, in: path, required: true, schema: { type: integer } }
 *     requestBody:
 *       content:
 *         application/json:
 *           schema: { $ref: '#/components/schemas/Product' }
 *     responses:
 *       200: { description: Producto actualizado }
 */
app.put("/products/:id", (req, res) => {
  const { name, price, description, stock } = req.body;
  const r = db.prepare("UPDATE products SET name = ?, price = ?, description = ?, stock = ? WHERE id = ?")
    .run(name, price, description, stock, req.params.id);
  if (r.changes === 0) return res.status(404).json({ error: "Producto no encontrado" });
  res.json({ id: Number(req.params.id), name, price, description, stock });
});

/**
 * @openapi
 * /products/{id}:
 *   delete:
 *     summary: Eliminar producto
 *     parameters:
 *       - { name: id, in: path, required: true, schema: { type: integer } }
 *     responses:
 *       200: { description: Producto eliminado }
 */
app.delete("/products/:id", (req, res) => {
  const r = db.prepare("DELETE FROM products WHERE id = ?").run(req.params.id);
  if (r.changes === 0) return res.status(404).json({ error: "Producto no encontrado" });
  res.json({ message: "Producto eliminado" });
});

app.listen(8003);
