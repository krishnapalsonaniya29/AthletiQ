# AthletIQ - Biomechanical Analysis & Exercise Algorithms

## 1. Core Mathematical Formulation

### 1.1 Joint Angle Calculation (3D Law of Cosines)
Given three landmarks $A$, $B$ (vertex joint), and $C$:
$$\vec{u} = A - B = (x_a - x_b, y_a - y_b, z_a - z_b)$$
$$\vec{v} = C - B = (x_c - x_b, y_c - y_b, z_c - z_b)$$
$$\theta = \arccos\left(\frac{\vec{u} \cdot \vec{v}}{\|\vec{u}\| \|\vec{v}\|}\right) \times \frac{180}{\pi}$$

The calculation is implemented in `BiomechanicsEngine.calculateAngle()`.

---

## 2. Exercise-Specific Finite State Machines (FSM)

### 2.1 Squat Analysis Algorithm
- **Key Joint**: Left & Right Knee Angle (Hip $\to$ Knee $\to$ Ankle).
- **Secondary Joint**: Hip Angle (Shoulder $\to$ Hip $\to$ Knee).
- **States**:
  1. `squatStanding`: Knee angle $> 160^\circ$
  2. `squatDescending`: Knee angle decreasing from $160^\circ \to 100^\circ$
  3. `squatBottom`: Knee angle $\le 100^\circ$ (full parallel depth achieved)
  4. `squatAscending`: Knee angle increasing from $100^\circ \to 160^\circ$
  5. **Rep Completed**: Transition from `squatAscending` back to `squatStanding`.
- **Form Errors Detected**:
  - Incomplete depth (reverse before reaching $100^\circ$).
  - Knee asymmetry ($|\theta_{left} - \theta_{right}| > 15^\circ$).
  - Excessive forward torso lean (Hip angle $< 60^\circ$).

### 2.2 Push-Up Analysis Algorithm
- **Key Joint**: Elbow Angle (Shoulder $\to$ Elbow $\to$ Wrist).
- **Body Alignment**: Shoulder $\to$ Hip $\to$ Ankle linearity score ($0-100$).
- **States**:
  1. `pushupPlank`: Elbows extended $> 155^\circ$, alignment $> 70$.
  2. `pushupDescending`: Elbows bending toward $90^\circ$.
  3. `pushupBottom`: Elbows $\le 90^\circ$ (chest near floor).
  4. `pushupAscending`: Pushing upward.
- **Form Errors Detected**:
  - Sagging hips (hip angle $< 150^\circ$).
  - Incomplete elbow extension at top.
  - Asymmetric arm press.

### 2.3 Bicep Curl Analysis Algorithm
- **Key Joint**: Elbow Angle (Shoulder $\to$ Elbow $\to$ Wrist).
- **Compensation Check**: Shoulder Angle (Elbow $\to$ Shoulder $\to$ Hip) must stay $< 45^\circ$.
- **States**:
  1. `curlExtended`: Elbow $> 150^\circ$.
  2. `curlCurling`: Moving upward.
  3. `curlContracted`: Elbow $\le 50^\circ$ (peak contraction).
  4. `curlReturning`: Controlled eccentric lowering.
- **Form Errors Detected**:
  - Elbow swinging / shoulder momentum compensation.
  - Partial rep (failing to extend to $150^\circ$ at bottom).

### 2.4 Lunge Analysis Algorithm
- **Key Joint**: Front Knee Angle ($\le 100^\circ$ at bottom).
- **States**:
  1. `lungeStanding`: Both legs extended.
  2. `lungeDescending`: Stepping forward and dropping back knee.
  3. `lungeBottom`: Front knee at $90^\circ-100^\circ$.
  4. `lungeReturning`: Driving through heel to stand.

---

## 3. Posture Validation Threshold (75%)
Before rep counting starts, the user must align with the target exercise starting posture:
- The system evaluates joint angles against the starting posture template.
- Once matching $\ge 75\%$ is maintained stably for **30 consecutive frames (~1 second)**, the state transitions from `postureValidating` to active tracking.
