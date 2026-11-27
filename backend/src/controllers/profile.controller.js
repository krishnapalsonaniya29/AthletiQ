// AthletIQ - Profile Controller
const profileService = require('../services/profile.service');

/**
 * @swagger
 * /profile:
 *   get:
 *     summary: Get current user's profile
 *     tags: [Profile]
 *     security:
 *       - bearerAuth: []
 *     responses:
 *       200:
 *         description: User profile data
 */
const getProfile = async (req, res, next) => {
  try {
    const profile = await profileService.getProfile(req.user.id);
    res.json({ success: true, data: profile });
  } catch (error) {
    next(error);
  }
};

/**
 * @swagger
 * /profile:
 *   put:
 *     summary: Update current user's profile
 *     tags: [Profile]
 *     security:
 *       - bearerAuth: []
 *     requestBody:
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               name: { type: string }
 *               age: { type: integer }
 *               weight: { type: number, description: Weight in kg }
 *               height: { type: number, description: Height in cm }
 *     responses:
 *       200:
 *         description: Profile updated successfully
 */
const updateProfile = async (req, res, next) => {
  try {
    const { name, age, weight, height } = req.body;
    const profile = await profileService.updateProfile(req.user.id, { name, age, weight, height });
    res.json({ success: true, message: 'Profile updated successfully.', data: profile });
  } catch (error) {
    next(error);
  }
};

module.exports = { getProfile, updateProfile };
