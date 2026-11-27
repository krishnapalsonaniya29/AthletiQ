// AthletIQ - Analytics Service
const prisma = require('../config/database');

/**
 * Gets overview analytics for a user
 */
const getOverview = async (userId) => {
  const sessions = await prisma.workoutSession.findMany({
    where: { userId, sessionStatus: 'completed' },
    select: {
      completedReps: true,
      averageFormAccuracy: true,
      durationSeconds: true,
    },
  });

  const totalWorkouts = sessions.length;
  const totalReps = sessions.reduce((sum, s) => sum + s.completedReps, 0);
  const totalDurationSeconds = sessions.reduce((sum, s) => sum + s.durationSeconds, 0);
  const avgFormAccuracy =
    totalWorkouts > 0
      ? sessions.reduce((sum, s) => sum + s.averageFormAccuracy, 0) / totalWorkouts
      : 0;

  return {
    totalWorkouts,
    totalReps,
    totalDurationSeconds,
    averageFormAccuracy: Math.round(avgFormAccuracy * 10) / 10,
  };
};

/**
 * Gets weekly analytics (last 7 days) for a user
 */
const getWeeklyAnalytics = async (userId) => {
  const sevenDaysAgo = new Date();
  sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 6);
  sevenDaysAgo.setHours(0, 0, 0, 0);

  const sessions = await prisma.workoutSession.findMany({
    where: {
      userId,
      sessionStatus: 'completed',
      startedAt: { gte: sevenDaysAgo },
    },
    select: {
      startedAt: true,
      completedReps: true,
      averageFormAccuracy: true,
      durationSeconds: true,
    },
    orderBy: { startedAt: 'asc' },
  });

  // Build 7-day map
  const days = [];
  for (let i = 6; i >= 0; i--) {
    const d = new Date();
    d.setDate(d.getDate() - i);
    d.setHours(0, 0, 0, 0);
    days.push({
      date: d.toISOString().split('T')[0],
      workouts: 0,
      reps: 0,
      averageFormAccuracy: 0,
      durationSeconds: 0,
      accuracySum: 0,
    });
  }

  sessions.forEach((s) => {
    const dateStr = s.startedAt.toISOString().split('T')[0];
    const day = days.find((d) => d.date === dateStr);
    if (day) {
      day.workouts += 1;
      day.reps += s.completedReps;
      day.accuracySum += s.averageFormAccuracy;
      day.durationSeconds += s.durationSeconds;
    }
  });

  return days.map((d) => ({
    date: d.date,
    workouts: d.workouts,
    reps: d.reps,
    averageFormAccuracy: d.workouts > 0 ? Math.round((d.accuracySum / d.workouts) * 10) / 10 : 0,
    durationSeconds: d.durationSeconds,
  }));
};

/**
 * Gets per-exercise analytics for a user
 */
const getExerciseAnalytics = async (userId) => {
  const result = await prisma.workoutSession.groupBy({
    by: ['exerciseId'],
    where: { userId, sessionStatus: 'completed' },
    _count: { id: true },
    _sum: { completedReps: true, durationSeconds: true },
    _avg: { averageFormAccuracy: true },
  });

  if (result.length === 0) return [];

  const exerciseIds = result.map((r) => r.exerciseId);
  const exercises = await prisma.exercise.findMany({
    where: { id: { in: exerciseIds } },
    select: { id: true, name: true, category: true },
  });

  const exerciseMap = exercises.reduce((map, e) => ({ ...map, [e.id]: e }), {});

  return result.map((r) => ({
    exercise: exerciseMap[r.exerciseId] || { id: r.exerciseId, name: 'Unknown', category: '' },
    totalSessions: r._count.id,
    totalReps: r._sum.completedReps || 0,
    totalDurationSeconds: r._sum.durationSeconds || 0,
    averageFormAccuracy: Math.round((r._avg.averageFormAccuracy || 0) * 10) / 10,
  }));
};

/**
 * Gets today's sessions for a user
 */
const getTodayAnalytics = async (userId) => {
  const todayStart = new Date();
  todayStart.setHours(0, 0, 0, 0);

  const todayEnd = new Date();
  todayEnd.setHours(23, 59, 59, 999);

  const sessions = await prisma.workoutSession.findMany({
    where: {
      userId,
      startedAt: { gte: todayStart, lte: todayEnd },
    },
    include: {
      exercise: { select: { id: true, name: true, category: true } },
    },
    orderBy: { startedAt: 'desc' },
  });

  return sessions;
};

module.exports = { getOverview, getWeeklyAnalytics, getExerciseAnalytics, getTodayAnalytics };
