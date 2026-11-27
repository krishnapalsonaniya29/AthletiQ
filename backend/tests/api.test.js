// AthletIQ Backend - Authentication Tests
// Run with: npm test

const request = require('supertest');
const app = require('../src/app');
const prisma = require('../src/config/database');

describe('Authentication API', () => {
  const testEmail = `test.${Date.now()}@example.com`;
  const testPassword = 'TestPassword1';
  let authToken;

  afterAll(async () => {
    // Cleanup test user
    await prisma.user.deleteMany({ where: { email: testEmail } }).catch(() => {});
    await prisma.$disconnect();
  });

  describe('POST /api/auth/register', () => {
    it('should register a new user successfully', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Test User',
        email: testEmail,
        password: testPassword,
        confirmPassword: testPassword,
      });

      expect(res.status).toBe(201);
      expect(res.body.success).toBe(true);
      expect(res.body.data.token).toBeDefined();
      expect(res.body.data.user.email).toBe(testEmail);
      expect(res.body.data.user.passwordHash).toBeUndefined();
      authToken = res.body.data.token;
    });

    it('should reject duplicate email registration', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Another User',
        email: testEmail,
        password: testPassword,
        confirmPassword: testPassword,
      });

      expect(res.status).toBe(409);
      expect(res.body.success).toBe(false);
    });

    it('should reject invalid email format', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Test',
        email: 'invalid-email',
        password: testPassword,
        confirmPassword: testPassword,
      });

      expect(res.status).toBe(400);
    });

    it('should reject weak passwords', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Test',
        email: 'weak@test.com',
        password: 'weak',
        confirmPassword: 'weak',
      });

      expect(res.status).toBe(400);
    });

    it('should reject mismatched passwords', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Test',
        email: 'mismatch@test.com',
        password: testPassword,
        confirmPassword: 'DifferentPassword1',
      });

      expect(res.status).toBe(400);
    });
  });

  describe('POST /api/auth/login', () => {
    it('should login with valid credentials', async () => {
      const res = await request(app).post('/api/auth/login').send({
        email: testEmail,
        password: testPassword,
      });

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.token).toBeDefined();
      authToken = res.body.data.token;
    });

    it('should reject invalid password', async () => {
      const res = await request(app).post('/api/auth/login').send({
        email: testEmail,
        password: 'WrongPassword1',
      });

      expect(res.status).toBe(401);
    });

    it('should reject non-existent email', async () => {
      const res = await request(app).post('/api/auth/login').send({
        email: 'nonexistent@test.com',
        password: testPassword,
      });

      expect(res.status).toBe(401);
    });
  });

  describe('GET /api/auth/me', () => {
    it('should return current user with valid token', async () => {
      const res = await request(app)
        .get('/api/auth/me')
        .set('Authorization', `Bearer ${authToken}`);

      expect(res.status).toBe(200);
      expect(res.body.data.email).toBe(testEmail);
    });

    it('should reject request without token', async () => {
      const res = await request(app).get('/api/auth/me');
      expect(res.status).toBe(401);
    });

    it('should reject request with invalid token', async () => {
      const res = await request(app)
        .get('/api/auth/me')
        .set('Authorization', 'Bearer invalidtoken');
      expect(res.status).toBe(401);
    });
  });
});

describe('Profile API', () => {
  let authToken;
  const userEmail = `profile.${Date.now()}@example.com`;

  beforeAll(async () => {
    const res = await request(app).post('/api/auth/register').send({
      name: 'Profile User',
      email: userEmail,
      password: 'ProfileTest1',
      confirmPassword: 'ProfileTest1',
    });
    authToken = res.body.data.token;
  });

  afterAll(async () => {
    await prisma.user.deleteMany({ where: { email: userEmail } }).catch(() => {});
  });

  it('should get user profile', async () => {
    const res = await request(app)
      .get('/api/profile')
      .set('Authorization', `Bearer ${authToken}`);

    expect(res.status).toBe(200);
    expect(res.body.data.email).toBe(userEmail);
  });

  it('should update user profile', async () => {
    const res = await request(app)
      .put('/api/profile')
      .set('Authorization', `Bearer ${authToken}`)
      .send({ age: 25, weight: 70, height: 175 });

    expect(res.status).toBe(200);
    expect(res.body.data.age).toBe(25);
    expect(res.body.data.weight).toBe(70);
    expect(res.body.data.height).toBe(175);
  });
});

describe('Exercise API', () => {
  let authToken;

  beforeAll(async () => {
    const res = await request(app).post('/api/auth/register').send({
      name: 'Exercise User',
      email: `exercise.${Date.now()}@example.com`,
      password: 'ExerciseTest1',
      confirmPassword: 'ExerciseTest1',
    });
    authToken = res.body.data.token;
  });

  it('should get exercises list', async () => {
    const res = await request(app)
      .get('/api/exercises')
      .set('Authorization', `Bearer ${authToken}`);

    expect(res.status).toBe(200);
    expect(res.body.data.exercises).toBeInstanceOf(Array);
  });

  it('should filter AI-supported exercises', async () => {
    const res = await request(app)
      .get('/api/exercises/supported')
      .set('Authorization', `Bearer ${authToken}`);

    expect(res.status).toBe(200);
    expect(res.body.data.every((e) => e.isSupported)).toBe(true);
  });

  it('should get exercise categories', async () => {
    const res = await request(app)
      .get('/api/exercises/categories')
      .set('Authorization', `Bearer ${authToken}`);

    expect(res.status).toBe(200);
    expect(res.body.data).toBeInstanceOf(Array);
  });
});
