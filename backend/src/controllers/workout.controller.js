// AthletIQ - Workout Controller
const workoutService = require('../services/workout.service');

/**
 * @swagger
 * /workouts:
 *   post:
 *     summary: Save a completed workout session
 *     tags: [Workouts]
 *     security:
 *       - bearerAuth: []
 */
const createWorkout = async (req, res, next) => {
  try {
    const session = await workoutService.createWorkoutSession(req.user.id, req.body);
    res.status(201).json({
      success: true,
      message: 'Workout session saved successfully.',
      data: session,
    });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /workouts:
 *   get:
 *     summary: Get all workout sessions for authenticated user
 *     tags: [Workouts]
 *     security:
 *       - bearerAuth: []
 */
const getWorkouts = async (req, res, next) => {
  try {
    const { page = 1, limit = 20 } = req.query;
    const result = await workoutService.getUserWorkouts(req.user.id, {
      page: parseInt(page),
      limit: Math.min(parseInt(limit), 100),
    });
    res.json({ success: true, data: result });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /workouts/{id}:
 *   get:
 *     summary: Get a specific workout session
 *     tags: [Workouts]
 *     security:
 *       - bearerAuth: []
 */
const getWorkoutById = async (req, res, next) => {
  try {
    const session = await workoutService.getWorkoutById(req.user.id, req.params.id);
    res.json({ success: true, data: session });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /workouts/{id}:
 *   put:
 *     summary: Update a workout session
 *     tags: [Workouts]
 *     security:
 *       - bearerAuth: []
 */
const updateWorkout = async (req, res, next) => {
  try {
    const session = await workoutService.updateWorkoutSession(req.user.id, req.params.id, req.body);
    res.json({ success: true, message: 'Workout updated.', data: session });
  } catch (error) {
    next(error);
  }
};

module.exports = { createWorkout, getWorkouts, getWorkoutById, updateWorkout };
