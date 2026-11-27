// AthletIQ Backend - Jest Test Configuration
module.exports = {
  testEnvironment: 'node',
  testMatch: ['**/tests/**/*.test.js'],
  coverageDirectory: 'coverage',
  collectCoverageFrom: ['src/**/*.js'],
  setupFilesAfterFramework: ['./tests/setup.js'],
};
