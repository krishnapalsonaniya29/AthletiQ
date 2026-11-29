// AthletIQ - Prisma Database Seed Script
// Seeds the exercise catalogue into PostgreSQL.
//
// The catalogue is the AI-tracked exercises. All are rep-countable and
// bodyweight-only (elbow circles use a chair, incline push-ups a raised surface). Re-running the seed is safe:
//   * exercises are upserted by datasetId; gifPath / imagePath in this file
//     are the source of truth and overwrite the DB values on every run;
//   * retired exercises are deleted only if no workout session references them
//     (a JSON backup is written first); otherwise they are kept as
//     catalogue-only (isSupported = false) so workout history stays intact.

const fs = require("fs");
const path = require("path");
const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

const exercises = [
  {
    datasetId: "squat-001",
    name: "Squats",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["quadriceps", "glutes", "hamstrings", "calves"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776801/squat_nv0njh.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983109/squats_rbmfr5.gif",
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
    difficulty: "beginner",
  },
  {
    datasetId: "pushup-001",
    name: "Push-Ups",
    category: "strength",
    bodyPart: "chest",
    targetMuscles: ["pectorals", "triceps", "anterior deltoids", "core"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776748/pushup_gn9e4g.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776747/pushup_dfcmxw.gif",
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
    difficulty: "beginner",
  },
  {
    datasetId: "lunge-001",
    name: "Lunges",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["quadriceps", "glutes", "hamstrings", "calves"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776742/lunge_njmbzg.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776741/lunge_idn4mc.gif",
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
    difficulty: "beginner",
  },
  {
    datasetId: "cross-armed-sit-up-001",
    name: "Cross-Armed Sit-Ups",
    category: "strength",
    bodyPart: "waist",
    targetMuscles: ["rectus abdominis", "obliques", "hip flexors"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776738/cross-armed_sit-up_cxxbok.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776737/cross-armed_sit-up_opy5ft.gif",
    description:
      "A core exercise that strengthens the abdominals through a full trunk curl.",
    instructions: [
      "Lie on your back with knees bent and feet flat on the floor.",
      "Cross your arms over your chest.",
      "Engage your abs and curl your upper body up toward your knees.",
      "Pause briefly at the top.",
      "Lower your back slowly to the floor.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "mountain-climber-001",
    name: "Mountain Climbers",
    category: "cardio",
    bodyPart: "waist",
    targetMuscles: ["core", "shoulders", "hip flexors"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776744/mountain_climber_h3pewa.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795776743/mountain_climber_ly2gtv.gif",
    description:
      "A dynamic full-body cardio exercise performed from a high plank.",
    instructions: [
      "Start in a high plank position, hands under shoulders.",
      "Drive one knee toward your chest.",
      "Return it and drive the other knee in.",
      "Keep your hips level and arms straight throughout.",
      "Each knee drive counts as one repetition.",
    ],
    difficulty: "intermediate",
  },
  {
    datasetId: "jumping-jack-001",
    name: "Jumping Jacks",
    category: "cardio",
    bodyPart: "full body",
    targetMuscles: [
      "deltoids",
      "calves",
      "hip abductors",
      "cardiovascular system",
    ],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/jumping_jacks_vgrfbu.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983107/jumping_jacks_dptary.gif",
    description:
      "A classic full-body cardio exercise that raises the heart rate and warms up the body.",
    instructions: [
      "Stand tall with feet together and arms by your sides.",
      "Jump your feet out wide while raising your arms overhead.",
      "Jump back to the starting position, lowering your arms.",
      "Keep your arms straight and land softly.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "glute-bridge-001",
    name: "Glute Bridges",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["glutes", "hamstrings", "lower back", "core"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983090/butt_bridge_x9d22q.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983108/butt_bridge_zvxpcg.gif",
    description:
      "A hip-extension exercise that strengthens the glutes and posterior chain.",
    instructions: [
      "Lie on your back with knees bent and feet flat, hip-width apart.",
      "Place your arms by your sides, palms down.",
      "Drive through your heels to lift your hips until knees, hips and shoulders form a straight line.",
      "Squeeze your glutes at the top.",
      "Lower your hips slowly back to the floor.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "pike-pushup-001",
    name: "Pike Push-Ups",
    category: "strength",
    bodyPart: "shoulders",
    targetMuscles: ["deltoids", "triceps", "upper chest", "core"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/pike_pushup_lgxmej.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983112/pike_pushup_ganoph.gif",
    description:
      "A bodyweight overhead-press variation that targets the shoulders.",
    instructions: [
      "Start in a push-up position, then walk your feet in and lift your hips into an inverted V.",
      "Keep your legs and arms straight.",
      "Bend your elbows to lower the top of your head toward the floor.",
      "Press back up until your arms are straight.",
      "Keep your hips high throughout.",
    ],
    difficulty: "intermediate",
  },
  {
    datasetId: "high-knees-001",
    name: "High Knees",
    category: "cardio",
    bodyPart: "upper legs",
    targetMuscles: ["hip flexors", "quadriceps", "calves", "core"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/high_knee_odbavx.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983106/high_knee_nuk2l3.gif",
    description:
      "A running-in-place cardio drill that drives the knees up to hip height.",
    instructions: [
      "Stand tall facing forward, feet hip-width apart.",
      "Drive one knee up to hip height.",
      "Lower it and immediately drive the other knee up.",
      "Stay tall and pump your arms.",
      "Each knee raise counts as one repetition.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "leg-raise-001",
    name: "Leg Raises",
    category: "strength",
    bodyPart: "waist",
    targetMuscles: ["lower abdominals", "hip flexors"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983108/leg_raise_lwccux.gif",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983108/leg_raise_lwccux.gif",
    description: "A lying core exercise that targets the lower abdominals.",
    instructions: [
      "Lie flat on your back with legs straight and arms by your sides.",
      "Keeping your legs straight and together, raise them until they point toward the ceiling.",
      "Lower them slowly until they are just above the floor.",
      "Do not let your lower back arch off the floor.",
    ],
    difficulty: "beginner",
  },
  // ── Simple, demo-friendly additions ──────────────────────────────────────
  {
    datasetId: "arm-raise-001",
    name: "Arm Raises",
    category: "mobility",
    bodyPart: "shoulders",
    targetMuscles: ["deltoids", "trapezius"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983090/arm_raises_s5l7vc.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983106/arm_raises_cxzy12.gif",
    description:
      "A simple shoulder mobility exercise: raise both arms from your sides to overhead. Can be done standing or seated.",
    instructions: [
      "Stand (or sit) tall facing forward, arms relaxed by your sides.",
      "Keeping your arms straight, raise them out and up until they are overhead.",
      "Pause briefly at the top.",
      "Lower your arms slowly back to your sides.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "lateral-raise-001",
    name: "Lateral Raises",
    category: "strength",
    bodyPart: "shoulders",
    targetMuscles: ["lateral deltoids", "supraspinatus"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/lateral_raise_bkfkgd.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983108/lateral_raise_pvp3pl.gif",
    description:
      "Raise both arms out to the sides up to shoulder height (a bodyweight T-raise).",
    instructions: [
      "Stand tall facing forward, arms by your sides.",
      "With straight arms, raise them out to the sides until they reach shoulder height.",
      "Hold for a moment, keeping your shoulders relaxed.",
      "Lower slowly back to your sides.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "side-bend-001",
    name: "Side Bends",
    category: "mobility",
    bodyPart: "waist",
    targetMuscles: ["obliques", "quadratus lumborum"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/side_bends_pqsajy.jpg",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/side_bends_pqsajy.jpg",
    description:
      "A standing sideways bend that stretches and strengthens the obliques. Each bend (left or right) counts as one rep.",
    instructions: [
      "Stand tall with feet hip-width apart, arms by your sides.",
      "Bend sideways at the waist, sliding one hand down your leg.",
      "Return to upright.",
      "Repeat to the other side.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "sumo-squat-001",
    name: "Sumo Squats",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["adductors", "glutes", "quadriceps"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983090/sumo_sqat_wnuqie.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983111/sumo_sqat_eo4bpw.gif",
    description:
      "A wide-stance squat that targets the inner thighs and glutes.",
    instructions: [
      "Stand with feet wider than shoulder-width, toes turned out.",
      "Clasp your hands at your chest.",
      "Squat down, pushing your knees out over your toes.",
      "Keep your chest up and drive back up to standing.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "good-morning-001",
    name: "Good Mornings",
    category: "strength",
    bodyPart: "back",
    targetMuscles: ["hamstrings", "glutes", "erector spinae"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/good_morning_pm2vp9.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983106/good_morning_bxt6jy.gif",
    description:
      "A bodyweight hip hinge that strengthens the hamstrings and lower back.",
    instructions: [
      "Stand side-on to the camera, feet hip-width apart, hands on your chest or behind your head.",
      "With a soft bend in the knees, push your hips back and lean your chest forward.",
      "Keep your back flat; go until your torso is close to horizontal.",
      "Squeeze your glutes to return to standing.",
    ],
    difficulty: "beginner",
  },
  // ── Requested additions ──────────────────────────────────────────────────
  {
    datasetId: "elbow-circle-001",
    name: "Elbow Circles (Seated)",
    category: "mobility",
    bodyPart: "shoulders",
    targetMuscles: ["deltoids", "rotator cuff", "trapezius"],
    equipment: "chair",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/elbow_circles_ppu2km.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983106/elbow_circles_d0efkg.gif",
    description:
      "A seated shoulder-mobility drill: with fingertips on your shoulders, draw big circles with your elbows.",
    instructions: [
      "Sit tall on a chair facing the camera.",
      "Place your fingertips on your shoulders, elbows down by your sides.",
      "Circle your elbows forward, up to shoulder height, back and down.",
      "Each full circle counts as one rep. Keep both elbows moving together.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "squat-overhead-reach-001",
    name: "Squat to Overhead Reach",
    category: "strength",
    bodyPart: "upper legs",
    targetMuscles: ["quadriceps", "glutes", "deltoids", "core"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795985119/Screenshot_2026-11-30_021321_mtvl2r.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795985062/squat_overhead_pkig14.gif",
    description:
      "A squat that finishes with a full overhead reach, combining leg strength and shoulder mobility.",
    instructions: [
      "Stand tall, feet shoulder-width apart.",
      "Squat down, keeping your chest up.",
      "Drive up to standing and reach both arms overhead.",
      "Lower your arms as you begin the next squat.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "incline-pushup-001",
    name: "Incline Push-Ups",
    category: "strength",
    bodyPart: "chest",
    targetMuscles: ["pectorals", "triceps", "anterior deltoids"],
    equipment: "bench or chair",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983091/incline_pushup_vj6o7r.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983108/incline_pushup_nbuosw.gif",
    description:
      "An easier push-up variation with the hands on a raised surface (bench, sturdy chair, table or box).",
    instructions: [
      "Place your hands on a raised surface, slightly wider than your shoulders.",
      "Walk your feet back until your body forms a straight line.",
      "Lower your chest toward the surface by bending your elbows.",
      "Push back up until your arms are straight.",
    ],
    difficulty: "beginner",
  },
  {
    datasetId: "diamond-pushup-001",
    name: "Diamond Push-Ups",
    category: "strength",
    bodyPart: "upper arms",
    targetMuscles: ["triceps", "pectorals", "anterior deltoids"],
    equipment: "body weight",
    imagePath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983090/diamond_pushup_d8g2de.png",
    gifPath:
      "https://res.cloudinary.com/dltnhcifl/image/upload/v1795983114/diamond_pushup_cgnov4.gif",
    description:
      "A triceps-focused push-up with the hands together under the chest.",
    instructions: [
      "Start in a high plank with your hands together under your chest (index fingers and thumbs forming a diamond).",
      "Keep your body in a straight line.",
      "Lower your chest toward your hands, elbows close to your body.",
      "Push back up until your arms are straight.",
    ],
    difficulty: "intermediate",
  },
].map((e) => ({ ...e, isSupported: true }));

// Exercises removed from the catalogue (equipment needed or not rep-based).
const retiredDatasetIds = [
  "bicep-curl-001", // dumbbells
  "shoulder-press-001", // dumbbells
  "deadlift-001", // barbell
  "tricep-dip-001", // needs a bench/chair
  "plank-001", // timed hold, no repetitions
];

async function retireExercises() {
  const retired = await prisma.exercise.findMany({
    where: { datasetId: { in: retiredDatasetIds } },
    include: { _count: { select: { workoutSessions: true } } },
  });
  if (retired.length === 0) return;

  const toDelete = retired.filter((e) => e._count.workoutSessions === 0);
  const toKeep = retired.filter((e) => e._count.workoutSessions > 0);

  if (toDelete.length > 0) {
    const dir = path.join(__dirname, "backups");
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(
      dir,
      `retired_exercises_${new Date().toISOString().replace(/[:.]/g, "-")}.json`,
    );
    fs.writeFileSync(
      file,
      JSON.stringify(
        toDelete.map(({ _count, ...e }) => e),
        null,
        2,
      ),
    );
    await prisma.exercise.deleteMany({
      where: { id: { in: toDelete.map((e) => e.id) } },
    });
    console.log(
      `  🗑️  Removed ${toDelete.map((e) => e.name).join(", ")} (backup: ${path.relative(process.cwd(), file)})`,
    );
  }
  for (const e of toKeep) {
    await prisma.exercise.update({
      where: { id: e.id },
      data: { isSupported: false },
    });
    console.log(
      `  📦 Kept ${e.name} as catalogue-only (${e._count.workoutSessions} saved session(s) reference it)`,
    );
  }
}

async function main() {
  console.log("🌱 Starting AthletIQ database seed...");

  for (const exercise of exercises) {
    await prisma.exercise.upsert({
      where: { datasetId: exercise.datasetId },
      update: {
        imagePath: exercise.imagePath,
        gifPath: exercise.gifPath,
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

  await retireExercises();

  console.log(`\n✨ Database seeded successfully!`);
  console.log(`   ${exercises.length} AI-tracked exercises\n`);
}

main()
  .catch((e) => {
    console.error("❌ Seed failed:", e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
