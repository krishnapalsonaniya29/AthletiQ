// AthletIQ - Profile Service
const prisma = require('../config/database');

/**
 * Gets the user's full profile
 */
const getProfile = async (userId) => {
  const profile = await prisma.userProfile.findUnique({
    where: { userId },
    include: {
      user: {
        select: { id: true, name: true, email: true, createdAt: true },
      },
    },
  });

  if (!profile) {
    const error = new Error('Profile not found.');
    error.statusCode = 404;
    throw error;
  }

  return {
    id: profile.user.id,
    name: profile.user.name,
    email: profile.user.email,
    age: profile.age,
    weight: profile.weight,
    height: profile.height,
    createdAt: profile.user.createdAt,
    updatedAt: profile.updatedAt,
  };
};

/**
 * Updates the user's profile
 */
const updateProfile = async (userId, { name, age, weight, height }) => {
  await prisma.$transaction(async (tx) => {
    if (name !== undefined) {
      await tx.user.update({
        where: { id: userId },
        data: { name },
      });
    }

    await tx.userProfile.upsert({
      where: { userId },
      create: { userId, age, weight, height },
      update: { age, weight, height },
    });
  });

  return getProfile(userId);
};

module.exports = { getProfile, updateProfile };
