# AthletIQ - Biomechanical Analysis & Exercise Algorithms

Code: `frontend/lib/features/biomechanics/`

| File | Responsibility |
|---|---|
| `biomechanics_engine.dart` | Vector maths: joint angles, torso lean, body-line offset, reliability checks, `ramp()` scoring, `EmaSmoother` |
| `exercise_config.dart` | **All tunable thresholds and weights** (posture threshold, hold time, angle thresholds, rep duration limits, scoring weights) |
| `rep_state_machine.dart` | Generic repetition FSM with hysteresis and debouncing |
| `exercise_rules.dart` | Exercise-specific visibility rules, starting-posture checks and technique checks |
| `exercise_analyzer.dart` | Orchestration: posture validation → tracking → completion, form scoring, feedback priority, session summary |
| `target_pose.dart` | Reference stick-figure poses (forward kinematics from joint angles) for the ghost overlay and demo animation |

Nineteen exercises are tracked, all without equipment (elbow circles use a chair to sit on; incline push-ups use any raised surface): Squats, Push-Ups, Lunges, Cross-Armed Sit-Ups, Mountain Climbers, Jumping Jacks, Glute Bridges, Pike Push-Ups, High Knees, Leg Raises, Arm Raises, Lateral Raises, Side Bends, Sumo Squats, Good Mornings, Elbow Circles (Seated), Squat to Overhead Reach, Incline Push-Ups and Diamond Push-Ups. Any other catalogue entry maps to `null` in `exerciseTypeFromName()` and the workout screen shows "AI tracking unavailable" instead of pretending to track it. (Bicep Curls, Shoulder Press, Deadlift, Tricep Dips and Plank were removed from tracking: they need equipment or, for Plank, have no repetitions.)

---

## 1. Core Mathematics

### 1.1 Joint angle
Given landmarks $A$, $B$ (vertex) and $C$:
$$\vec{u} = A - B,\quad \vec{v} = C - B,\quad \theta = \arccos\left(\frac{\vec{u} \cdot \vec{v}}{\|\vec{u}\| \|\vec{v}\|}\right) \times \frac{180}{\pi}$$

`BiomechanicsEngine.angle()` returns `null` (never `NaN`) for zero-length vectors or non-finite input. Joint angles use **MediaPipe world landmarks** (metres), which are not distorted by the image aspect ratio.

| Angle | Landmarks |
|---|---|
| Knee | hip → knee → ankle |
| Hip | shoulder → hip → knee |
| Elbow | shoulder → elbow → wrist |
| Shoulder (upper arm vs torso) | elbow → shoulder → hip |
| Body line | shoulder → hip → ankle |

### 1.2 Reliability
A landmark is used only if `visibility ≥ 0.5` and it lies inside the frame. Any angle that touches an unreliable landmark is `null`; such frames neither advance nor reset the rep state machine.

### 1.3 Smoothing
Every measurement is smoothed with an exponential moving average, $s_t = s_{t-1} + \alpha (x_t - s_{t-1})$ with $\alpha = 0.5$. A signal resets if no sample arrived for 500 ms, so values from before an occlusion never leak into new measurements.

---

## 2. Repetition State Machine

Every exercise is a single-angle movement between a start position and a far end, so one generic FSM (`RepStateMachine`) is driven by an exercise-specific signal. Most go from a high angle to a low one; **inverted** movements (Jumping Jacks, Glute Bridges) go low → high → low and are handled by negating angles internally:

```
TOP ──(angle < topExit)──▶ DESCENDING ──(angle ≤ bottomEnter)──▶ BOTTOM ──(angle > bottomExit)──▶ ASCENDING ──(angle ≥ topEnter)──▶ TOP  (+1 rep)
                              │ angle ≥ topEnter → TOP, "insufficient depth" (no rep)
                                                                     ASCENDING: angle drops ≥ 20° below its peak → "incomplete return" (no rep)
```

Safeguards:
* **Hysteresis**: separate enter/exit thresholds at the top and bottom.
* **Debouncing**: every transition must hold for 2 consecutive reliable frames.
* **Duration limits**: reps under 500 ms are rejected as noise; attempts over 12 s are abandoned.
* **Target**: counting stops when the configured target is reached.
* **Partial visibility while tracking**: once validated, a frame only needs the landmarks of the counted joint (e.g. one arm for push-ups); the other checks skip what they cannot see.
* **After pause**: any half-finished rep is discarded and the starting posture is validated again; completed reps are kept.

| Exercise | Signal (view) | start enter / exit | far-end enter / exit |
|---|---|---|---|
| Squat | mean knee angle (front) | 160° / 150° | 100° / 110° |
| Push-up | elbow, better-visible arm (side) | 150° / 140° | 110° / 120° |
| Lunge | front (more bent) knee (front/side) | 155° / 145° | 105° / 115° |
| Cross-armed sit-up | hip angle shoulder–hip–knee (side) | 110° / 100° | 75° / 85° |
| Mountain climber | hip angle, **one FSM per leg** (side) | 140° / 130° | 105° / 115° |
| Jumping jack | arm abduction elbow–shoulder–hip, *inverted* (front) | 40° / 50° | 140° / 130° |
| Glute bridge | hip angle, *inverted* (side) | 145° / 152° | 165° / 160° |
| Pike push-up | elbow (side) | 150° / 140° | 110° / 120° |
| High knees | hip angle, **one FSM per leg** (front) | 155° / 145° | 115° / 125° |
| Leg raise | hip angle (side) | 155° / 145° | 110° / 120° |
| Arm raise | arm elevation elbow–shoulder–hip, *inverted* (front) | 40° / 50° | 145° / 135° |
| Lateral raise | arm elevation, *inverted* (front) | 35° / 45° | 78° / 70° |
| Side bend | sideways torso tilt (image), *inverted*, either side (front) | 8° / 12° | 20° / 16° |
| Sumo squat | mean knee angle, wide stance (front) | 160° / 150° | 105° / 115° |
| Good morning | hip angle, hip hinge (side, standing) | 160° / 150° | 120° / 130° |
| Elbow circles (seated) | upper-arm elevation in the image, *inverted* (front) — one circle = one up/down cycle | 45° / 55° | 80° / 72° |
| Squat to overhead reach | mean knee angle (front) + **finishing reach**: arm elevation ≥ 140° within 1.5 s | 160° / 150° | 105° / 115° |
| Incline push-up | elbow, hands on a raised surface (side) | 150° / 140° | 110° / 120° |
| Diamond push-up | elbow, hands together (side) | 150° / 140° | 115° / 125° |

**Finishing movement** (`FinishRequirement`): for squat to overhead reach, the rep is held after the knees straighten until the arms reach overhead (≥ 140°, 1.5 s window). If the reach is missed the rep still counts but is marked incorrect (−30 points) with the feedback "Reach your arms fully overhead as you stand", so counting never stalls.

Elbow circles use image-space arm elevation, so only the head, shoulders and arms need to be in view while seated.

Mountain climbers and high knees run one state machine per leg and every knee drive counts as one rep (minimum 250 ms per rep).

---

## 3. Starting-Posture Validation

Before counting starts:
1. A person must be detected ("Waiting for person detection").
2. The exercise's required landmarks must be visible and in frame ("Move backward to show your full body", "Full body not visible"). Push-ups also require a side view ("Adjust your camera position").
3. The starting-posture score (below) must be **≥ 75 %** continuously for **1 second** ("Checking posture" → "Correct posture detected — ready to start!").

The posture score is a weighted mean of exercise-specific checks. It is **not** derived from landmark visibility.

| Exercise | Checks (weight) |
|---|---|
| Squat | knees extended (0.35), hips extended (0.25), torso upright (0.2), stance ≈ shoulder width (0.2, front view only) |
| Push-up | arms extended (0.35), straight shoulder–hip–ankle line (0.4), body horizontal (0.25) |
| Sit-up | lying back (0.4), knees bent 55–115° (0.35), arms crossed (0.25) |
| Mountain climber | arms extended (0.35), both legs back (0.35), plank position (0.3) |
| Jumping jack | arms by sides (0.4), standing straight (0.3), feet together (0.3) |
| Glute bridge | lying back (0.4), knees bent 60–110° (0.35), hips down (0.25) |
| Pike push-up | arms extended (0.35), hips high / inverted V (0.4), legs straight (0.25) |
| High knees | legs straight (0.4), hips extended (0.3), torso upright (0.3) |
| Leg raise | lying back (0.35), legs straight (0.35), legs down (0.3) |
| Lunge | both legs extended (0.5), hips extended (0.25), torso upright (0.25) |
| Arm raise / Lateral raise | arms by your sides (0.5), standing tall (0.25), arms straight (0.25) |
| Side bend | torso upright (0.6), legs straight (0.4) |
| Sumo squat | legs straight (0.35), wide stance ≥ 1.5 × shoulder width (0.4), torso upright (0.25) |
| Good morning | standing tall (0.4), legs straight (0.35), torso upright (0.25) |
| Elbow circles (seated) | fingertips on shoulders (0.5), elbows down (0.25), sitting tall (0.25) |
| Squat to overhead reach | knees extended (0.4), hips extended (0.3), torso upright (0.3) |
| Incline push-up | arms extended (0.35), straight body (0.4), inclined plank 18–65° (0.25) |
| Diamond push-up | arms extended (0.3), straight body (0.35), plank position (0.15), hands together (0.2) |

---

## 4. Form Accuracy

Each check is scored 0–100 with a linear `ramp(value, good, bad)`: 100 at the "good" value, 0 at the "bad" value. Checks whose landmarks are not visible, or which are not meaningful in the current phase (e.g. knee valgus while standing), return `null` and are **excluded**, so the user is never penalised for what the camera cannot see.

**Live form accuracy** (shown during the workout) = weighted mean of the technique checks, EMA-smoothed. The HUD also shows the reason (the weakest failing check).

**Rep score**:
$$\text{repScore} = \frac{w_T \cdot \overline{\text{technique}}_{\text{rep}} + w_R \cdot \text{ROM}}{w_T + w_R},\quad w_T = 0.6,\ w_R = 0.4$$
where $\text{ROM} = \text{ramp}(\text{deepest angle}, \text{romFull}, \text{romNone})$. A rep is **correct** when repScore ≥ 70.

**Session average form accuracy** = mean rep score (0 if no reps were completed). MediaPipe detection confidence is never used as a form score.

| Exercise | Technique checks (weight) | ROM 100 % → 0 % |
|---|---|---|
| Squat | knee alignment (knee width / ankle width, front view, 0.4) · back alignment / torso lean (0.35) · left–right symmetry (0.25) | knee 95° → 140° |
| Push-up | body alignment, with sag vs pike detection (0.6) · legs straight (0.4) | elbow 90° → 140° |
| Sit-up | arms stay crossed (0.5) · knees stay bent (0.5) | hip 60° → 100° |
| Mountain climber | hips level / no pike (0.6) · arms straight (0.4) | hip 85° → 125° |
| Jumping jack | arms straight (0.4) · feet apart at the top (0.6) | arm 160° → 110° |
| Glute bridge | knees at ~90° (1.0) | hip 175° → 150° |
| Pike push-up | hips high (0.6) · legs straight (0.4) | elbow 90° → 140° |
| High knees | torso upright (1.0) | hip 95° → 135° |
| Leg raise | legs straight (1.0) | hip 95° → 135° |
| Lunge | torso upright (0.35) · front knee over ankle (0.4) · shoulders level / balance (0.25, front view) | knee 95° → 135° |
| Arm raise | arms straight (0.4) · torso still (0.3) · arms together (0.3) | arm 160° → 115° |
| Lateral raise | arms straight (0.35) · stop at shoulder height (0.3) · arms together (0.35) | arm 88° → 60° |
| Side bend | bend sideways, not forward (0.6) · legs straight (0.4) | tilt 28° → 14° |
| Sumo squat | knees out (0.4, while moving) · chest up (0.35) · stance wide (0.25) | knee 95° → 140° |
| Good morning | hinge, don't squat: knees nearly straight (1.0) | hip 100° → 145° |
| Elbow circles (seated) | hands on shoulders (0.6) · elbows together (0.4) | elevation 95° → 65° |
| Squat to overhead reach | knee alignment (0.5, while moving) · back alignment (0.5); missed reach −30 | knee 95° → 140° |
| Incline push-up | body alignment (0.7) · legs straight (0.3) | elbow 90° → 140° |
| Diamond push-up | body alignment (0.4) · legs straight (0.25) · hands together (0.35) | elbow 95° → 140° |

---

## 5. Feedback Priority

One message is shown at a time, chosen in this order:
1. Tracking problems (no person, body not visible, wrong camera angle)
2. Rep events for ~1.2–1.8 s ("Rep completed!", "Improve squat depth", "Fully extend your arm before the next rep")
3. The most severe failing technique check (by weight × deficit); its joints are drawn red on the skeleton
4. The phase hint ("Lower your hips", "Return to the standing position")

---

## 6. Session Summary

`ExerciseAnalyzer.buildSummary()` produces completed / correct / incorrect reps, average form accuracy, average rep duration, incomplete attempts, time to validate posture, per-joint min/max/mean angles and per-issue rep counts. These are stored via `POST /api/workouts` as `metrics` (e.g. `average_rep_score`, `leftKnee_min_deg`) and `feedback` (e.g. "Your knees are moving inward (3 reps)").

The summary screen also shows an **AthletIQ performance score** (display only, not stored):

$$\text{performance} = 0.7 \cdot \text{accuracy} + 30 \cdot \min\left(1, \frac{\text{reps}}{\text{target}}\right)$$

with the messages "Outstanding Biomechanical Precision!" (≥ 85), "Good Form. Keep Practicing!" (≥ 70) and "Focus On Controlled Range of Motion." (below 70).

The session is submitted once (`WorkoutProvider.endSession()` is memoised). If the backend is unreachable it is queued in `SharedPreferences` and uploaded at the start of the next workout. A workout ended before the target is saved with `sessionStatus: interrupted`.

---

## 7. Reference Skeleton (posture guidance)

`target_pose.dart` defines, for every exercise, a **ghost** starting pose (in the camera view used during validation) and a **demo** start/peak pair. Poses are specified as joint angles and converted to joint positions with 2-D forward kinematics (torso length = 1), so limb lengths stay constant and the demo can interpolate smoothly.

* **Ghost overlay** (`GhostPosePainter`): during posture validation the starting pose is drawn as a white line skeleton over the camera preview, anchored at the user's hip centre, scaled to the user's torso length and mirrored to face the same way. Joints belonging to a failing posture check are drawn red. With no person detected, the ghost is shown centred as a guide.
* **Demo card** (`TargetPoseDemo`): a small animated stick figure that loops start → peak → start.

A unit test converts each exercise's reference poses into landmark frames and runs them through the real analyzer: the ghost and demo start pose must pass posture validation, and one demo start → peak → start cycle must count exactly one repetition. This keeps the reference poses consistent with the counting thresholds.

### Live workout HUD

The HUD is deliberately minimal so the user stays visible: a small top row (close, exercise name + status, compact `03/10` rep counter that pulses on each rep), a see-through demo card (collapses to a round button once tracking starts; tap either to open the full demo sheet with the counting rule and camera tips), and one translucent bottom bar (posture/form ring, a single feedback line, the live counted angle and a pause button). Tapping the bottom bar expands the posture checklist or form details.

The demo draws the counted joint angle as a live amber arc with its value, so the animation shows exactly what the rep counter measures. The same stick-figure guide appears in the exercise detail screen's **Watch Demo** dialog.
