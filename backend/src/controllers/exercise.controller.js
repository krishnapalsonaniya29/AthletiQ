// AthletIQ - Exercise Controller
const exerciseService = require('../services/exercise.service');

/**
 * @swagger
 * /exercises:
 *   get:
 *     summary: Get all exercises with optional filtering
 *     tags: [Exercises]
 *     parameters:
 *       - in: query
 *         name: page
 *         schema: { type: integer, default: 1 }
 *       - in: query
 *         name: limit
 *         schema: { type: integer, default: 20 }
 *       - in: query
 *         name: search
 *         schema: { type: string }
 *       - in: query
 *         name: category
 *         schema: { type: string }
 *       - in: query
 *         name: bodyPart
 *         schema: { type: string }
 *       - in: query
 *         name: isSupported
 *         schema: { type: boolean }
 */
const getExercises = async (req, res, next) => {
  try {
    const { page = 1, limit = 20, search, category, bodyPart, isSupported } = req.query;
    const result = await exerciseService.getExercises({
      page: parseInt(page),
      limit: Math.min(parseInt(limit), 100),
      search,
      category,
      bodyPart,
      isSupported,
    });
    res.json({ success: true, data: result });
  } catch (error) {
    next(error);
  }
};

const getExerciseById = async (req, res, next) => {
  try {
    const exercise = await exerciseService.getExerciseById(req.params.id);
    res.json({ success: true, data: exercise });
  } catch (error) {
    next(error);
  }
};

const getCategories = async (req, res, next) => {
  try {
    const categories = await exerciseService.getCategories();
    res.json({ success: true, data: categories });
  } catch (error) {
    next(error);
  }
};

const getSupportedExercises = async (req, res, next) => {
  try {
    const exercises = await exerciseService.getSupportedExercises();
    res.json({ success: true, data: exercises });
  } catch (error) {
    next(error);
  }
};

module.exports = { getExercises, getExerciseById, getCategories, getSupportedExercises };
