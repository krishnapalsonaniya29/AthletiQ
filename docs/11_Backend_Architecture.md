# 11 · Backend Architecture & Security

## 1. Layered Architecture

```
HTTP request
   │
   ▼
[app.js] Helmet → CORS → global rate limit (/api/) → JSON body parser (10 MB)
   │
   ▼
[routes/*.routes.js]  auth · profile · exercises · workouts · analytics
   │   per-route: authLimiter (auth only) → authenticate (JWT) → validate(Zod)
   ▼
[controllers/*.controller.js]   read params/body, call service, send { success, data }
   │
   ▼
[services/*.service.js]         business rules, ownership checks, Prisma queries
   │
   ▼
[config/database.js]            Prisma client singleton
   │
   ▼
PostgreSQL
   (errors at any layer → next(err) → notFound / errorHandler)
```

| Layer | Files | Responsibility |
|---|---|---|
| Entry | `server.js` | Load `.env`, start server, graceful shutdown on SIGINT/SIGTERM |
| App | `src/app.js` | Middleware, Swagger (`/api-docs`), `/health`, route mounting |
| Routes | 5 files | URL → middleware chain → controller |
| Middleware | `auth.middleware.js`, `error.middleware.js`, `notFound.middleware.js` | JWT auth, central error mapping, 404 |
| Validation | `validators/schemas.js` | Zod schemas + `validate()` middleware |
| Controllers | 5 files | HTTP only, no database code |
| Services | 5 files | All logic and database access |
| Config | `database.js`, `cloudinary.js` | Prisma singleton (query logging in development), Cloudinary SDK |

**Why this split?** Controllers stay thin and services can be reused and tested without HTTP. The database is only touched in services.

## 2. Notable Service Logic

| Service | Logic |
|---|---|
| `auth.service` | Duplicate-email check (409); bcrypt hash; user + empty profile created in **one transaction**; JWT `{ userId }` signed with `JWT_SECRET`; login uses the same error for unknown email and wrong password (prevents account enumeration) |
| `profile.service` | Name update + profile upsert in one transaction |
| `exercise.service` | Case-insensitive search over name/category/body part; filters; pagination; AI-supported first |
| `workout.service` | Verifies the exercise exists; clamps accuracy to 0–100; derives `incorrectReps` if missing; creates the session with nested metrics and feedback in one write; **ownership check** (403) on read and update |
| `analytics.service` | Overview totals; 7-day buckets (empty days filled with zeros); `groupBy` per exercise; today's sessions |

## 3. Security

| # | Measure | Implementation |
|---|---|---|
| 1 | Password hashing | bcryptjs, `BCRYPT_ROUNDS` (default 12) |
| 2 | Stateless auth | JWT HS256, expiry `JWT_EXPIRES_IN` (default 7d); the middleware also confirms the user still exists |
| 3 | Clear token errors | `TOKEN_EXPIRED`, `INVALID_TOKEN`, `USER_NOT_FOUND` codes |
| 4 | Input validation | Zod: password strength, email format, numeric ranges, enum status, string lengths |
| 5 | Rate limiting | 100 req / 15 min per IP on `/api/`; 10 req / 15 min on register/login |
| 6 | HTTP headers | Helmet |
| 7 | CORS | Configurable origin, limited methods and headers |
| 8 | SQL injection | Prisma parameterised queries only |
| 9 | Data isolation | Every workout query is filtered by `req.user.id`; direct access by ID checks ownership |
| 10 | Error hiding | 500 messages replaced with a generic text in production |
| 11 | Secrets | `.env` (not committed); `.env.example` is the template |

## 4. Central Error Handling

| Error | Response |
|---|---|
| Prisma `P2002` (unique violation) | 409 |
| Prisma `P2025` (record not found) | 404 |
| `JsonWebTokenError` / `TokenExpiredError` | 401 |
| `ZodError` | 400 with field list |
| Service error with `statusCode` | that status + message |
| Anything else | 500 |

## 5. Known Limitations

- Logout is client-side only: there is no token denylist or refresh token.
- `PUT /workouts/:id` has no Zod schema.
- Cloudinary and multer are configured, but no upload route exists yet; media URLs are set through the seed.
- Workout and analytics endpoints have no automated tests yet.
