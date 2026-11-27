// AthletIQ - Analytics Controller
const analyticsService = require('../services/analytics.service');

/**
 * @swagger
 * /analytics/overview:
 *   get:
 *     summary: Get overall performance overview
 *     tags: [Analytics]
 *     security:
 *       - bearerAuth: []
 */
const getOverview = async (req, res, next) => {
  try {
    const data = await analyticsService.getOverview(req.user.id);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /analytics/weekly:
 *   get:
 *     summary: Get last 7 days workout analytics
 *     tags: [Analytics]
 *     security:
 *       - bearerAuth: []
 */
const getWeekly = async (req, res, next) => {
  try {
    const data = await analyticsService.getWeeklyAnalytics(req.user.id);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /analytics/exercises:
 *   get:
 *     summary: Get per-exercise performance analytics
 *     tags: [Analytics]
 *     security:
 *       - bearerAuth: []
 */
const getExercises = async (req, res, next) => {
  try {
    const data = await analyticsService.getExerciseAnalytics(req.user.id);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /analytics/today:
 *   get:
 *     summary: Get today's workout sessions
 *     tags: [Analytics]
 *     security:
 *       - bearerAuth: []
 */
const getToday = async (req, res, next) => {
  try {
    const data = await analyticsService.getTodayAnalytics(req.user.id);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
};

module.exports = { getOverview, getWeekly, getExercises, getToday };
