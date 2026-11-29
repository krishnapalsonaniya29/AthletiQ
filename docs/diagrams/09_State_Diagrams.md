# 09 · State Diagrams

## 9.1 Repetition state machine (`RepStateMachine`)

Normal movements (angle high at the start, low at the far end, e.g. squat knee). Inverted movements (jumping jacks, glute bridges, arm raises…) use the same machine with angles negated. Every transition must hold for 2 consecutive reliable frames.

```mermaid
stateDiagram-v2
    [*] --> TOP

    TOP --> DESCENDING : angle < topExit (start attempt)
    DESCENDING --> BOTTOM : angle ≤ bottomEnter
    DESCENDING --> TOP : angle ≥ topEnter / insufficientDepth
    BOTTOM --> ASCENDING : angle > bottomExit
    ASCENDING --> TOP : angle ≥ topEnter / COMPLETED, or tooFast if < 500 ms
    ASCENDING --> BOTTOM : angle ≤ bottomEnter again (bounce, no double count)
    ASCENDING --> DESCENDING : drops ≥ 20° below peak / incompleteReturn
    DESCENDING --> ASCENDING : attempt > 12 s / timedOut
    BOTTOM --> ASCENDING : attempt > 12 s / timedOut

    note right of TOP
        Start position. A timed-out attempt
        must return here before the next one
        and is never counted.
    end note
    note right of BOTTOM
        Valid depth reached.
        Deepest angle recorded for ROM score.
    end note
```

`insufficientDepth` is only reported if the user clearly moved (more than min(10°, ⅓ of the start-to-depth range) past `topExit`), so small sway is ignored silently.

## 9.2 Workout stage (`WorkoutStage` in `ExerciseAnalyzer`)

```mermaid
stateDiagram-v2
    [*] --> validating
    validating --> tracking : posture ≥ 75 % held 1 s
    tracking --> validating : resume after pause (requireRevalidation, half rep discarded)
    tracking --> complete : reps = target
    complete --> [*]
```

Ending early is handled by `WorkoutScreen` (confirmation dialog → `buildSummary()` → status `interrupted`), not by an analyzer state.

## 9.3 Validation status (`ValidationStatus`)

The status shown on the posture card during the `validating` stage (simplified: a lost person or lost landmarks can occur from any state).

```mermaid
stateDiagram-v2
    [*] --> waitingForPerson
    waitingForPerson --> bodyNotVisible : person found, landmarks missing
    waitingForPerson --> adjustCamera : wrong view (e.g. need side view)
    waitingForPerson --> aligning : body visible
    bodyNotVisible --> aligning : landmarks visible
    adjustCamera --> aligning : correct view
    aligning --> checking : posture score ≥ 75 %
    checking --> aligning : score drops below 75 %
    checking --> ready : held for 1 s
    aligning --> waitingForPerson : person lost
    checking --> waitingForPerson : person lost
    ready --> [*]
```

## 9.4 Workout session status and save state

```mermaid
stateDiagram-v2
    [*] --> active : startSession()
    active --> completed : target reached
    active --> interrupted : ended early
    completed --> saving
    interrupted --> saving
    saving --> saved : POST /api/workouts 201
    saving --> pendingSync : network error, queued locally
    pendingSync --> saved : syncPendingWorkouts() at next workout
    saved --> [*]
```

## 9.5 Authentication state

```mermaid
stateDiagram-v2
    [*] --> Unknown : app start
    Unknown --> Authenticated : token valid (/auth/me 200)
    Unknown --> Unauthenticated : no token / 401
    Unauthenticated --> Authenticated : login / register success
    Authenticated --> Unauthenticated : logout or any 401 (token deleted)
```
