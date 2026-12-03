package com.example.auth;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@SpringBootApplication
@RestController
public class AuthApplication {

    private final JdbcTemplate db;

    public AuthApplication(JdbcTemplate db) {
        this.db = db;
    }

    public static void main(String[] args) {
        SpringApplication.run(AuthApplication.class, args);
    }

    record LoginRequest(String username, String password) {}

    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "ok");
    }

    @PostMapping("/login")
    public ResponseEntity<Map<String, Object>> login(@RequestBody LoginRequest req) {
        Integer count = db.queryForObject(
                "SELECT COUNT(*) FROM credentials WHERE username = ? AND password = ?",
                Integer.class, req.username(), req.password());
        boolean valid = count > 0;

        db.update("INSERT INTO login_logs (username, success) VALUES (?, ?)", req.username(), valid ? 1 : 0);

        if (valid) {
            return ResponseEntity.ok(Map.of("valid", true, "message", "Credenciales validas"));
        }
        return ResponseEntity.status(401).body(Map.of("valid", false, "message", "Credenciales invalidas"));
    }
}
