import sqlite3
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

app = FastAPI(title="Users API")
DB = "/data/users.db"


class User(BaseModel):
    name: str
    email: str
    password: str


def db():
    con = sqlite3.connect(DB)
    con.row_factory = sqlite3.Row
    return con


with db() as con:
    con.execute("""CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT, email TEXT, password TEXT)""")


@app.post("/users", status_code=201)
def create_user(user: User):
    with db() as con:
        cur = con.execute("INSERT INTO users (name, email, password) VALUES (?, ?, ?)",
                          (user.name, user.email, user.password))
    return {"id": cur.lastrowid, "name": user.name, "email": user.email}


@app.get("/users")
def list_users():
    rows = db().execute("SELECT id, name, email FROM users").fetchall()
    return [dict(r) for r in rows]


@app.get("/users/{id}")
def get_user(id: int):
    r = db().execute("SELECT id, name, email FROM users WHERE id = ?", (id,)).fetchone()
    if r is None:
        raise HTTPException(404, "Usuario no encontrado")
    return dict(r)


@app.put("/users/{id}")
def update_user(id: int, user: User):
    with db() as con:
        cur = con.execute("UPDATE users SET name = ?, email = ?, password = ? WHERE id = ?",
                          (user.name, user.email, user.password, id))
    if cur.rowcount == 0:
        raise HTTPException(404, "Usuario no encontrado")
    return {"id": id, "name": user.name, "email": user.email}


@app.delete("/users/{id}")
def delete_user(id: int):
    with db() as con:
        cur = con.execute("DELETE FROM users WHERE id = ?", (id,))
    if cur.rowcount == 0:
        raise HTTPException(404, "Usuario no encontrado")
    return {"message": "Usuario eliminado"}
