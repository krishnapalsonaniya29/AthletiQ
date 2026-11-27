# AthletIQ - Backend Architecture & Security Model

## 1. Express.js Layered Architecture

```
HTTP Request
     │
     ▼
[Security Middleware] (Helmet, CORS, Express-Rate-Limit)
     │
     ▼
[Routing Layer] (routes/*.routes.js)
     │
     ▼
[Authentication & Validation] (auth.middleware.js, schemas.js via Zod)
     │
     ▼
[Controller Layer] (controllers/*.controller.js)
     │
     ▼
[Service Layer] (services/*.service.js)
     │
     ▼
[Prisma ORM Layer] (database.js)
     │
     ▼
PostgreSQL Database
```

---

## 2. Security Implementations

1. **Password Hashing**: Bcrypt with 12 salt rounds.
2. **Stateless JWT Authorization**: Signed with SHA-256 HMAC, verified on all private endpoints.
3. **Strict Request Validation**: Zod schemas validate and sanitize all payload structures before hitting business logic.
4. **Rate Limiting**:
   - Global: 100 requests / 15 minutes.
   - Authentication endpoints: 10 requests / 15 minutes.
5. **Helmet**: Protects HTTP headers (XSS filter, frameguard, noSniff).
6. **Data Isolation**: Strict user-ownership enforcement preventing cross-tenant access to workout records.
