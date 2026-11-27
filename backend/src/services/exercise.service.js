// AthletIQ - Exercise Service
const prisma = require('../config/database');

/**
 * Gets all exercises with optional filtering and pagination
 */
const getExercises = async ({ page = 1, limit = 20, search, category, bodyPart, isSupported }) => {
  const skip = (page - 1) * limit;

  const where = {};
  if (search) {
    where.OR = [
      { name: { contains: search, mode: 'insensitive' } },
      { category: { contains: search, mode: 'insensitive' } },
      { bodyPart: { contains: search, mode: 'insensitive' } },
    ];
  }
  if (category) where.category = { equals: category, mode: 'insensitive' };
  if (bodyPart) where.bodyPart = { equals: bodyPart, mode: 'insensitive' };
  if (isSupported !== undefined) where.isSupported = isSupported === 'true' || isSupported === true;

  const [exercises, total] = await Promise.all([
    prisma.exercise.findMany({
      where,
      skip,
      take: limit,
      orderBy: [{ isSupported: 'desc' }, { name: 'asc' }],
      select: {
        id: true,
        datasetId: true,
        name: true,
        category: true,
        bodyPart: true,
        targetMuscles: true,
        equipment: true,
        imagePath: true,
        gifPath: true,
        isSupported: true,
        difficulty: true,
      },
    }),
    prisma.exercise.count({ where }),
  ]);

  return {
    exercises,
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
 * Gets a single exercise by ID
 */
const getExerciseById = async (id) => {
  const exercise = await prisma.exercise.findUnique({
    where: { id },
  });

  if (!exercise) {
    const error = new Error('Exercise not found.');
    error.statusCode = 404;
    throw error;
  }

  return exercise;
};

/**
 * Gets all unique exercise categories
 */
const getCategories = async () => {
  const categories = await prisma.exercise.findMany({
    select: { category: true },
    distinct: ['category'],
    orderBy: { category: 'asc' },
  });

  return categories.map((c) => c.category);
};

/**
 * Gets all AI-supported exercises
 */
const getSupportedExercises = async () => {
  return prisma.exercise.findMany({
    where: { isSupported: true },
    orderBy: { name: 'asc' },
  });
};

module.exports = { getExercises, getExerciseById, getCategories, getSupportedExercises };
