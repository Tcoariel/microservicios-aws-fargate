CREATE TABLE IF NOT EXISTS credentials (
    username TEXT PRIMARY KEY,
    password TEXT
);

CREATE TABLE IF NOT EXISTS login_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT,
    success INTEGER,
    date TEXT DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO credentials VALUES ('admin', '1234');
