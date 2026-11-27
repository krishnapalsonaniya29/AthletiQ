// AthletIQ - Profile Routes
const express = require('express');
const router = express.Router();
const profileController = require('../controllers/profile.controller');
const { authenticate } = require('../middleware/auth.middleware');
const { validate, profileUpdateSchema } = require('../validators/schemas');

/**
 * @swagger
 * tags:
 *   name: Profile
 *   description: User profile management
 */
router.get('/', authenticate, profileController.getProfile);
router.put('/', authenticate, validate(profileUpdateSchema), profileController.updateProfile);

module.exports = router;
