// AthletIQ - Analytics Routes
const express = require('express');
const router = express.Router();
const analyticsController = require('../controllers/analytics.controller');
const { authenticate } = require('../middleware/auth.middleware');

/**
 * @swagger
 * tags:
 *   name: Analytics
 *   description: Performance analytics
 */
router.get('/overview', authenticate, analyticsController.getOverview);
router.get('/weekly', authenticate, analyticsController.getWeekly);
router.get('/exercises', authenticate, analyticsController.getExercises);
router.get('/today', authenticate, analyticsController.getToday);

module.exports = router;
