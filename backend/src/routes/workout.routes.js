// AthletIQ - Workout Routes
const express = require('express');
const router = express.Router();
const workoutController = require('../controllers/workout.controller');
const { authenticate } = require('../middleware/auth.middleware');
const { validate, workoutSessionSchema } = require('../validators/schemas');

/**
 * @swagger
 * tags:
 *   name: Workouts
 *   description: Workout session management
 */
router.post('/', authenticate, validate(workoutSessionSchema), workoutController.createWorkout);
router.get('/', authenticate, workoutController.getWorkouts);
router.get('/:id', authenticate, workoutController.getWorkoutById);
router.put('/:id', authenticate, workoutController.updateWorkout);

module.exports = router;
