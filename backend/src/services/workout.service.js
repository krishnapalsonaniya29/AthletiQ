// AthletIQ - Workout Service
const prisma = require('../config/database');

/**
 * Creates a new workout session
 */
const createWorkoutSession = async (userId, data) => {
  const {
    exerciseId,
    targetReps,
    completedReps,
    correctReps,
    incorrectReps,
    averageFormAccuracy,
    durationSeconds,
    startedAt,
    completedAt,
    sessionStatus,
    metrics = [],
    feedback = [],
  } = data;

  // Validate exercise exists
  const exercise = await prisma.exercise.findUnique({ where: { id: exerciseId } });
  if (!exercise) {
    const error = new Error('Exercise not found.');
    error.statusCode = 404;
    throw error;
  }

  // Validate numeric fields
  const clampedAccuracy = Math.max(0, Math.min(100, averageFormAccuracy));

  const session = await prisma.workoutSession.create({
    data: {
      userId,
      exerciseId,
      targetReps,
      completedReps,
      correctReps,
      incorrectReps: incorrectReps || (completedReps - correctReps),
      averageFormAccuracy: clampedAccuracy,
      durationSeconds,
      startedAt: new Date(startedAt),
      completedAt: completedAt ? new Date(completedAt) : null,
      sessionStatus,
      metrics: {
        create: metrics.map((m) => ({
          metricName: m.metricName,
          metricValue: m.metricValue,
        })),
      },
      feedback: {
        create: feedback.map((f) => ({
          feedbackType: f.feedbackType,
          feedbackMessage: f.feedbackMessage,
        })),
      },
    },
    include: {
      exercise: { select: { name: true, category: true } },
      metrics: true,
      feedback: true,
    },
  });

  return session;
};

/**
 * Gets all workout sessions for a user
 */
const getUserWorkouts = async (userId, { page = 1, limit = 20 }) => {
  const skip = (page - 1) * limit;

  const [sessions, total] = await Promise.all([
    prisma.workoutSession.findMany({
      where: { userId },
      skip,
      take: limit,
      orderBy: { startedAt: 'desc' },
      include: {
        exercise: { select: { id: true, name: true, category: true, bodyPart: true } },
        metrics: true,
        feedback: true,
      },
    }),
    prisma.workoutSession.count({ where: { userId } }),
  ]);

  return {
    sessions,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
      hasNext: page < Math.ceil(total / limit),
      hasPrev: page > 1,
    },
  };
};

/**
 * Gets a single workout session (ownership enforced)
 */
const getWorkoutById = async (userId, sessionId) => {
  const session = await prisma.workoutSession.findUnique({
    where: { id: sessionId },
    include: {
      exercise: true,
      metrics: true,
      feedback: true,
    },
  });

  if (!session) {
    const error = new Error('Workout session not found.');
    error.statusCode = 404;
    throw error;
  }

  if (session.userId !== userId) {
    const error = new Error('Access denied. You do not own this workout session.');
    error.statusCode = 403;
    throw error;
  }

  return session;
};

/**
 * Updates a workout session (ownership enforced)
 */
const updateWorkoutSession = async (userId, sessionId, data) => {
  const session = await prisma.workoutSession.findUnique({ where: { id: sessionId } });

  if (!session) {
    const error = new Error('Workout session not found.');
    error.statusCode = 404;
    throw error;
  }

  if (session.userId !== userId) {
    const error = new Error('Access denied.');
    error.statusCode = 403;
    throw error;
  }

  return prisma.workoutSession.update({
    where: { id: sessionId },
    data: {
      sessionStatus: data.sessionStatus,
      completedReps: data.completedReps,
      averageFormAccuracy: data.averageFormAccuracy,
      completedAt: data.completedAt ? new Date(data.completedAt) : undefined,
    },
    include: {
      exercise: { select: { name: true, category: true } },
    },
  });
};

module.exports = { createWorkoutSession, getUserWorkouts, getWorkoutById, updateWorkoutSession };
