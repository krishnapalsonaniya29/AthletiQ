// AthletIQ - Prisma Database Seed Script
// Seeds initial exercise data into PostgreSQL

const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

// Initial 4 AI-supported exercises (MVP)
const aiSupportedExercises = [
  {
    datasetId: "squat-001",
    name: "Squats",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["quadriceps", "glutes", "hamstrings", "calves"],
    equipment: "body weight",
    description:
      "A fundamental lower-body compound exercise that targets the quadriceps, glutes, and hamstrings.",
    instructions: [
      "Stand with feet shoulder-width apart.",
      "Keep your back straight and chest up.",
      "Bend your knees and push your hips back as if sitting in a chair.",
      "Lower until thighs are parallel to the floor or slightly below.",
      "Press through your heels to return to the starting position.",
      "Keep your knees aligned with your toes throughout.",
    ],
    isSupported: true,
    difficulty: "beginner",
  },
  {
    datasetId: "pushup-001",
    name: "Push-Ups",
    category: "strength",
    bodyPart: "chest",
    targetMuscles: ["pectorals", "triceps", "anterior deltoids", "core"],
    equipment: "body weight",
    description:
      "A classic upper-body pushing exercise that develops chest, shoulder, and tricep strength.",
    instructions: [
      "Start in a high plank position with hands slightly wider than shoulder-width.",
      "Keep your body in a straight line from head to heels.",
      "Lower your chest toward the floor by bending your elbows.",
      "Keep elbows at about 45 degrees from your body.",
      "Push back up until arms are fully extended.",
      "Avoid letting your hips sag or rise during the movement.",
    ],
    isSupported: true,
    difficulty: "beginner",
  },
  {
    datasetId: "bicep-curl-001",
    name: "Bicep Curls",
    category: "strength",
    bodyPart: "upper arms",
    targetMuscles: ["biceps brachii", "brachialis", "brachioradialis"],
    equipment: "dumbbell",
    description:
      "An isolation exercise targeting the biceps for arm strength and definition.",
    instructions: [
      "Stand or sit with a dumbbell in each hand, arms fully extended.",
      "Keep your upper arms stationary and close to your torso.",
      "Curl the weights upward while contracting the biceps.",
      "Continue curling until the dumbbells are at shoulder level.",
      "Slowly lower the weights back to the starting position.",
      "Avoid swinging your body or using momentum.",
    ],
    isSupported: true,
    difficulty: "beginner",
  },
  {
    datasetId: "lunge-001",
    name: "Lunges",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["quadriceps", "glutes", "hamstrings", "calves"],
    equipment: "body weight",
    description:
      "A unilateral lower-body exercise that improves leg strength, balance, and coordination.",
    instructions: [
      "Stand tall with feet hip-width apart.",
      "Take a large step forward with one foot.",
      "Lower your hips until both knees are bent at approximately 90 degrees.",
      "Keep your front knee directly above your ankle.",
      "Keep your back knee hovering just above the ground.",
      "Push through your front heel to return to starting position.",
      "Alternate legs with each repetition.",
    ],
    isSupported: true,
    difficulty: "beginner",
  },
];

// Additional catalogue exercises (not AI-supported)
const additionalExercises = [
  {
    datasetId: "plank-001",
    name: "Plank",
    category: "strength",
    bodyPart: "waist",
    targetMuscles: ["core", "transverse abdominis", "obliques"],
    equipment: "body weight",
    description:
      "An isometric core exercise that builds stability and endurance.",
    instructions: [
      "Start in a forearm plank position.",
      "Keep your body in a straight line from head to heels.",
      "Engage your core and hold the position.",
      "Do not let your hips sag or rise.",
    ],
    isSupported: false,
    difficulty: "beginner",
  },
  {
    datasetId: "mountain-climber-001",
    name: "Mountain Climbers",
    category: "cardio",
    bodyPart: "waist",
    targetMuscles: ["core", "shoulders", "hip flexors"],
    equipment: "body weight",
    description: "A dynamic full-body cardio exercise.",
    instructions: [
      "Start in a high plank position.",
      "Drive one knee toward your chest.",
      "Quickly switch legs.",
      "Maintain a strong plank position throughout.",
    ],
    isSupported: false,
    difficulty: "intermediate",
  },
  {
    datasetId: "cross-armed-sit-up-001",
    name: "cross-armed sit-up",
    category: "cardio",
    bodyPart: "cardiovascular system",
    targetMuscles: ["abdominals"],
    equipment: "body weight",
    description: "A classic cardiovascular exercise.",
    instructions: [
      "Lie flat on your back with your knees bent and feet flat on the ground. Cross your arms over your chest. Engaging your abs, lift your upper body off the ground towards your knees. Pause for a moment at the top, then slowly lower your upper body back down to the starting position. Repeat for the desired number of repetitions.",
    ],
    isSupported: false,
    difficulty: "beginner",
  },
  {
    datasetId: "tricep-dip-001",
    name: "Tricep Dips",
    category: "strength",
    bodyPart: "upper arms",
    targetMuscles: ["triceps", "anterior deltoids"],
    equipment: "body weight",
    description: "An upper-body exercise targeting the triceps.",
    instructions: [
      "Sit on the edge of a stable chair.",
      "Place hands beside your hips.",
      "Slide off the edge and lower your body.",
      "Push back up until arms are extended.",
    ],
    isSupported: false,
    difficulty: "beginner",
  },
  {
    datasetId: "shoulder-press-001",
    name: "Shoulder Press",
    category: "strength",
    bodyPart: "shoulders",
    targetMuscles: ["deltoids", "triceps", "trapezius"],
    equipment: "dumbbell",
    description: "A compound overhead pressing movement.",
    instructions: [
      "Hold dumbbells at shoulder height with palms forward.",
      "Press the weights directly overhead.",
      "Lower back to shoulder level in a controlled manner.",
    ],
    isSupported: false,
    difficulty: "intermediate",
  },
  {
    datasetId: "deadlift-001",
    name: "Deadlift",
    category: "strength",
    bodyPart: "back",
    targetMuscles: ["hamstrings", "glutes", "erector spinae", "traps"],
    equipment: "barbell",
    description: "A fundamental compound lift for posterior chain strength.",
    instructions: [
      "Stand with the barbell over your mid-foot.",
      "Hinge at the hips and grip the bar.",
      "Drive through your heels and extend your hips.",
      "Lower the bar under control.",
    ],
    isSupported: false,
    difficulty: "intermediate",
  },
];

async function main() {
  console.log("🌱 Starting AthletIQ database seed...");

  // Seed all exercises
  const allExercises = [...aiSupportedExercises, ...additionalExercises];

  for (const exercise of allExercises) {
    await prisma.exercise.upsert({
      where: { datasetId: exercise.datasetId },
      update: {
        name: exercise.name,
        category: exercise.category,
        bodyPart: exercise.bodyPart,
        targetMuscles: exercise.targetMuscles,
        equipment: exercise.equipment,
        description: exercise.description,
        instructions: exercise.instructions,
        isSupported: exercise.isSupported,
        difficulty: exercise.difficulty,
      },
      create: exercise,
    });
    console.log(`  ✅ Seeded: ${exercise.name}`);
  }

  console.log(`\n✨ Database seeded successfully!`);
  console.log(`   ${aiSupportedExercises.length} AI-supported exercises`);
  console.log(`   ${additionalExercises.length} catalogue-only exercises`);
  console.log(`   ${allExercises.length} total exercises\n`);
}

main()
  .catch((e) => {
    console.error("❌ Seed failed:", e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
