// AthletIQ - Zod Validation Schemas
const { z } = require('zod');

const registerSchema = z.object({
  name: z
    .string()
    .min(2, 'Name must be at least 2 characters')
    .max(100, 'Name must not exceed 100 characters')
    .trim(),
  email: z.string().email('Invalid email address').toLowerCase().trim(),
  password: z
    .string()
    .min(8, 'Password must be at least 8 characters')
    .max(128, 'Password must not exceed 128 characters')
    .regex(
      /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/,
      'Password must contain at least one uppercase letter, one lowercase letter, and one digit'
    ),
  confirmPassword: z.string(),
}).refine((data) => data.password === data.confirmPassword, {
  message: 'Passwords do not match',
  path: ['confirmPassword'],
});

const loginSchema = z.object({
  email: z.string().email('Invalid email address').toLowerCase().trim(),
  password: z.string().min(1, 'Password is required'),
});

const profileUpdateSchema = z.object({
  name: z.string().min(2).max(100).trim().optional(),
  age: z.number().int().min(1).max(150).optional().nullable(),
  weight: z.number().min(1).max(500).optional().nullable(),
  height: z.number().min(50).max(300).optional().nullable(),
});

const workoutSessionSchema = z.object({
  exerciseId: z.string().uuid('Invalid exercise ID'),
  targetReps: z.number().int().min(1).max(1000),
  completedReps: z.number().int().min(0).max(1000),
  correctReps: z.number().int().min(0).max(1000),
  incorrectReps: z.number().int().min(0).max(1000),
  averageFormAccuracy: z.number().min(0).max(100),
  durationSeconds: z.number().int().min(0),
  startedAt: z.string().datetime(),
  completedAt: z.string().datetime().optional().nullable(),
  sessionStatus: z.enum(['completed', 'interrupted', 'active']).default('completed'),
  metrics: z.array(z.object({
    metricName: z.string().min(1).max(100),
    metricValue: z.number(),
  })).optional().default([]),
  feedback: z.array(z.object({
    feedbackType: z.string().min(1).max(50),
    feedbackMessage: z.string().min(1).max(500),
  })).optional().default([]),
});

const paginationSchema = z.object({
  page: z.string().transform(Number).pipe(z.number().int().min(1)).optional().default('1'),
  limit: z.string().transform(Number).pipe(z.number().int().min(1).max(100)).optional().default('20'),
});

/**
 * Middleware factory for request body validation
 */
const validate = (schema) => (req, res, next) => {
  try {
    req.body = schema.parse(req.body);
    next();
  } catch (error) {
    return res.status(400).json({
      success: false,
      message: 'Validation failed.',
      errors: error.errors?.map((e) => ({
        field: e.path.join('.'),
        message: e.message,
      })),
    });
  }
};

module.exports = {
  registerSchema,
  loginSchema,
  profileUpdateSchema,
  workoutSessionSchema,
  paginationSchema,
  validate,
};
