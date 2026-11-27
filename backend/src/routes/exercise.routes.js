// AthletIQ - Exercise Routes
const express = require('express');
const router = express.Router();
const exerciseController = require('../controllers/exercise.controller');
const { authenticate } = require('../middleware/auth.middleware');

/**
 * @swagger
 * tags:
 *   name: Exercises
 *   description: Exercise catalogue
 */
router.get('/', authenticate, exerciseController.getExercises);
router.get('/categories', authenticate, exerciseController.getCategories);
router.get('/supported', authenticate, exerciseController.getSupportedExercises);
router.get('/:id', authenticate, exerciseController.getExerciseById);

module.exports = router;
