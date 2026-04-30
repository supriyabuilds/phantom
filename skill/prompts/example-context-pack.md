# Example context pack

This is what Claude Code assembles and sends to each reviewer. Reading through one example is the fastest way to understand what Phantom actually does on a real task.

The example below is for an `implement` task. Plans, major bugs, and minor bugs follow the same structure with different emphasis.

---

## Task shape

`implement`

## Original user request

> Add a Redis-backed rate limiter to the `/api/login` endpoint. Limit to 5 attempts per IP per minute. If the limit is exceeded, return 429 with a Retry-After header.

## Proposed change

**File: `src/middleware/rate_limit.ts` (new file)**

```typescript
import { Redis } from "ioredis";
import { Request, Response, NextFunction } from "express";

const redis = new Redis(process.env.REDIS_URL!);

export function rateLimit(maxAttempts: number, windowSeconds: number) {
  return async (req: Request, res: Response, next: NextFunction) => {
    const key = `ratelimit:${req.ip}:${req.path}`;
    const count = await redis.incr(key);

    if (count === 1) {
      await redis.expire(key, windowSeconds);
    }

    if (count > maxAttempts) {
      const ttl = await redis.ttl(key);
      res.setHeader("Retry-After", String(ttl));
      return res.status(429).json({ error: "rate limit exceeded" });
    }

    next();
  };
}
```

**File: `src/routes/auth.ts` (modified)**

```diff
 import { Router } from "express";
 import { loginHandler } from "../handlers/auth";
+import { rateLimit } from "../middleware/rate_limit";

 const router = Router();

-router.post("/login", loginHandler);
+router.post("/login", rateLimit(5, 60), loginHandler);

 export default router;
```

**File: `src/middleware/rate_limit.test.ts` (new file)**

```typescript
import { rateLimit } from "./rate_limit";
// ... test setup omitted for brevity
test("allows up to maxAttempts within window", async () => {
  const middleware = rateLimit(5, 60);
  for (let i = 0; i < 5; i++) {
    await middleware(req, res, next);
    expect(res.status).not.toHaveBeenCalledWith(429);
  }
});

test("returns 429 with Retry-After when limit exceeded", async () => {
  const middleware = rateLimit(2, 60);
  await middleware(req, res, next);
  await middleware(req, res, next);
  await middleware(req, res, next);
  expect(res.status).toHaveBeenCalledWith(429);
  expect(res.setHeader).toHaveBeenCalledWith("Retry-After", expect.any(String));
});
```

## Rationale

The user asked for IP-based rate limiting on login. Redis INCR with a TTL is the simplest correct implementation — atomic counter, automatic expiry, no race conditions. The middleware is generic so other endpoints can reuse it. Retry-After is set from the remaining TTL so the client knows when to retry.

## Project conventions

From `CONVENTIONS.md`:

- Middleware lives in `src/middleware/`
- Tests sit next to the file they test, named `<file>.test.ts`
- Errors use the existing JSON error shape: `{ error: string }`
- Environment variables are accessed at module load, not at request time

## Required verdict format

Return a single JSON object. No prose outside the JSON. No markdown fences.

```json
{
  "verdict": "approve" | "revise" | "reject",
  "blocking_issues": ["..."],
  "non_blocking_notes": ["..."],
  "confidence": "low" | "medium" | "high"
}
```

---

A reviewer reading this might return something like:

```json
{
  "verdict": "revise",
  "blocking_issues": [
    "The Redis client is created at module load with a non-null assertion on REDIS_URL. If the env var is missing, the entire process crashes on import rather than failing the request gracefully. Move the client creation inside the middleware factory or fail loudly with a clear error at startup.",
    "The middleware uses req.ip without configuring Express trust proxy. Behind a load balancer, every request will share the LB's IP and the rate limit will apply globally instead of per-client."
  ],
  "non_blocking_notes": [
    "Consider using a sliding window algorithm instead of fixed window if traffic patterns are bursty around minute boundaries.",
    "The test file imports from ./rate_limit but the test setup for req/res/next is omitted. Make sure the actual test file has a real setup."
  ],
  "confidence": "high"
}
```

The first issue is a real silent-failure problem. Tests pass. The endpoint works in dev. The first time REDIS_URL is misconfigured in staging, the whole service fails to start. A solo model can ship this. A foreign reviewer reading it cold tends to flag it.

The second issue is the kind of thing Codex catches but Gemini might not, or vice versa. That is the lineage diversity working as intended.
